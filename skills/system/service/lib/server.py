#!/usr/bin/env python3
"""
zenix-service: HTTP server exposing skills on Tailscale network.

Usage:
    python server.py [--port PORT] [--host HOST]

Endpoints:
    GET  /health           Health check
    GET  /services         List hosted skills
    POST /{skill}/{cmd}    Execute skill command
"""

import argparse
import json
import os
import subprocess
import sys
import time
from http.server import HTTPServer, BaseHTTPRequestHandler
from pathlib import Path
from typing import Any, Optional
import socket

# Configuration
DEFAULT_PORT = 8900
DEFAULT_HOST = "0.0.0.0"
ZENIX_ROOT = os.environ.get("ZENIX_ROOT", str(Path.home() / ".zenix"))
SKILLS_DIR = Path(ZENIX_ROOT) / "skills"
SERVICE_DIR = SKILLS_DIR / "system" / "service"
ACL_CONFIG = SERVICE_DIR / "config" / "acl.yaml"
DATA_DIR = Path(ZENIX_ROOT) / "data" / "service"


def get_hostname() -> str:
    """Get this machine's Tailscale hostname or fallback to system hostname."""
    try:
        result = subprocess.run(
            ["tailscale", "status", "--json"],
            capture_output=True, text=True, timeout=5
        )
        if result.returncode == 0:
            data = json.loads(result.stdout)
            return data.get("Self", {}).get("HostName", socket.gethostname())
    except Exception:
        pass
    return socket.gethostname()


def get_tailscale_identity(source_ip: str) -> dict:
    """Get device and user identity from Tailscale for a source IP."""
    try:
        result = subprocess.run(
            ["tailscale", "whois", source_ip, "--json"],
            capture_output=True, text=True, timeout=5
        )
        if result.returncode == 0:
            data = json.loads(result.stdout)
            return {
                "device": data.get("Node", {}).get("ComputedName", "unknown"),
                "user": data.get("UserProfile", {}).get("LoginName", "unknown"),
                "tailscale": True
            }
    except Exception:
        pass

    # Fallback for non-Tailscale connections (localhost, etc.)
    return {
        "device": "localhost" if source_ip.startswith("127.") else "unknown",
        "user": os.environ.get("USER", "unknown"),
        "tailscale": False
    }


def load_yaml(path: Path) -> dict:
    """Load YAML file using yq."""
    if not path.exists():
        return {}
    try:
        result = subprocess.run(
            ["yq", "-o", "json", str(path)],
            capture_output=True, text=True, timeout=5
        )
        if result.returncode == 0:
            data = json.loads(result.stdout)
            return data if isinstance(data, dict) else {}
    except Exception:
        pass
    return {}


def load_acl_config() -> dict:
    """Load service ACL config."""
    return load_yaml(ACL_CONFIG)


def discover_local_skills() -> list:
    """Discover skills that have service.yaml configured."""
    skills = []

    for category in ["system", "core", "community", "local"]:
        category_dir = SKILLS_DIR / category
        if not category_dir.exists():
            continue

        for skill_dir in category_dir.iterdir():
            if not skill_dir.is_dir():
                continue

            service_config = skill_dir / "config" / "service.yaml"
            users_config = skill_dir / "config" / "users.yaml"

            if service_config.exists():
                config = load_yaml(service_config)
                users = load_yaml(users_config)

                service = config.get("service", {})
                skill_info = {
                    "name": skill_dir.name,
                    "category": category,
                    "mode": service.get("mode", "fastest"),
                    "timeout_ms": service.get("timeout_ms", 5000),
                    "commands": service.get("commands", {}),
                    "accounts": list(users.get("users", {}).keys()) if users else None
                }
                skills.append(skill_info)

    return skills


def check_access(identity: dict, skill_name: str, config: dict) -> tuple[bool, str]:
    """Check if device+user has access to skill. Returns (allowed, reason)."""
    if not config:
        return True, "no_config"
    services = config.get("services") or {}
    skill_config = services.get(skill_name, {})

    # If skill not in config, deny by default
    if not skill_config:
        # Allow if no services.yaml exists (development mode)
        if not services:
            return True, "no_config"
        return False, "skill_not_configured"

    access_rules = skill_config.get("access", [])
    if not access_rules:
        return True, "no_access_rules"

    device = identity.get("device", "unknown")
    user = identity.get("user", "unknown")

    for rule in access_rules:
        rule_device = rule.get("device", "*")
        rule_user = rule.get("user", "*")

        device_match = rule_device == "*" or rule_device == device
        user_match = rule_user == "*" or rule_user == user

        if device_match and user_match:
            return True, "access_granted"

    return False, "access_denied"


def check_command_permission(user: str, skill_name: str, command: str) -> tuple[bool, str]:
    """Check if user has permission for this command in skill's users.yaml."""
    for category in ["system", "core", "community", "local"]:
        users_path = SKILLS_DIR / category / skill_name / "config" / "users.yaml"
        if users_path.exists():
            users_config = load_yaml(users_path)
            users = users_config.get("users", {})

            # If no users defined, allow all
            if not users:
                return True, "no_users_defined"

            user_config = users.get(user)
            if not user_config:
                return False, "user_not_found"

            allowed_commands = user_config.get("commands", [])
            if not allowed_commands or command in allowed_commands:
                return True, "command_allowed"
            else:
                return False, "command_not_allowed"

    # No users.yaml found, allow all
    return True, "no_users_config"


def execute_skill(skill_name: str, command: str, args: list, user: str, timeout_ms: int) -> dict:
    """Execute a skill command and return result."""
    start_time = time.time()

    # Build command
    cmd = ["zenix", skill_name, command] + args
    env = os.environ.copy()
    env["ZENIX_SERVICE_USER"] = user

    try:
        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=timeout_ms / 1000,
            env=env
        )

        duration_ms = int((time.time() - start_time) * 1000)

        return {
            "ok": result.returncode == 0,
            "exit_code": result.returncode,
            "stdout": result.stdout,
            "stderr": result.stderr,
            "duration_ms": duration_ms,
            "host": get_hostname()
        }
    except subprocess.TimeoutExpired:
        duration_ms = int((time.time() - start_time) * 1000)
        return {
            "ok": False,
            "exit_code": -1,
            "stdout": "",
            "stderr": f"Command timed out after {timeout_ms}ms",
            "duration_ms": duration_ms,
            "host": get_hostname()
        }
    except Exception as e:
        duration_ms = int((time.time() - start_time) * 1000)
        return {
            "ok": False,
            "exit_code": -1,
            "stdout": "",
            "stderr": str(e),
            "duration_ms": duration_ms,
            "host": get_hostname()
        }


class ServiceHandler(BaseHTTPRequestHandler):
    """HTTP request handler for zenix-service."""

    # Class-level state
    skills_cache: list = []
    config_cache: dict = {}
    hostname: str = ""

    def log_message(self, format: str, *args) -> None:
        """Override to use custom logging."""
        # Could write to log file here
        pass

    def send_json(self, data: dict, status: int = 200) -> None:
        """Send JSON response."""
        body = json.dumps(data, indent=2).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", len(body))
        self.end_headers()
        self.wfile.write(body)

    def get_identity(self) -> dict:
        """Get caller identity from Tailscale."""
        client_ip = self.client_address[0]
        return get_tailscale_identity(client_ip)

    def do_GET(self) -> None:
        """Handle GET requests."""
        path = self.path.split("?")[0]

        if path == "/health":
            self.send_json({"status": "ok", "host": self.hostname})

        elif path == "/services":
            self.send_json({
                "host": self.hostname,
                "port": DEFAULT_PORT,
                "skills": self.skills_cache
            })

        else:
            self.send_json({"error": "not_found"}, 404)

    def do_POST(self) -> None:
        """Handle POST requests for skill execution."""
        path = self.path.split("?")[0].strip("/")
        parts = path.split("/")

        if len(parts) < 2:
            self.send_json({"error": "invalid_path", "message": "Expected /{skill}/{command}"}, 400)
            return

        skill_name = parts[0]
        command = parts[1]

        # Check if skill exists
        skill_exists = any(s["name"] == skill_name for s in self.skills_cache)
        if not skill_exists:
            self.send_json({
                "error": "skill_not_found",
                "skill": skill_name
            }, 404)
            return

        # Get identity
        identity = self.get_identity()

        # Check service-level access
        allowed, reason = check_access(identity, skill_name, self.config_cache)
        if not allowed:
            self.send_json({
                "error": "access_denied",
                "reason": reason,
                "device": identity.get("device"),
                "user": identity.get("user")
            }, 403)
            return

        # Check command permission
        user = identity.get("user", "unknown")
        allowed, reason = check_command_permission(user, skill_name, command)
        if not allowed:
            self.send_json({
                "error": "command_not_allowed",
                "reason": reason,
                "user": user,
                "command": command
            }, 403)
            return

        # Parse request body
        content_length = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(content_length).decode() if content_length > 0 else "{}"

        try:
            request = json.loads(body)
        except json.JSONDecodeError:
            self.send_json({"error": "invalid_json"}, 400)
            return

        args = request.get("args", [])

        # Get timeout from skill config
        timeout_ms = 5000  # default
        for skill in self.skills_cache:
            if skill["name"] == skill_name:
                cmd_config = skill.get("commands", {}).get(command, {})
                timeout_ms = cmd_config.get("timeout_ms", skill.get("timeout_ms", 5000))
                break

        # Execute skill
        result = execute_skill(skill_name, command, args, user, timeout_ms)

        status = 200 if result["ok"] else 200  # Always 200, check exit_code
        self.send_json(result, status)


def main():
    parser = argparse.ArgumentParser(description="zenix-service HTTP server")
    parser.add_argument("--port", type=int, default=DEFAULT_PORT, help="Port to listen on")
    parser.add_argument("--host", default=DEFAULT_HOST, help="Host to bind to")
    args = parser.parse_args()

    # Initialize cache
    ServiceHandler.hostname = get_hostname()
    ServiceHandler.skills_cache = discover_local_skills()
    ServiceHandler.config_cache = load_acl_config()

    # Ensure data directory exists
    DATA_DIR.mkdir(parents=True, exist_ok=True)

    # Write PID file
    pid_file = DATA_DIR / "server.pid"
    pid_file.write_text(str(os.getpid()))

    # Start server
    server = HTTPServer((args.host, args.port), ServiceHandler)
    print(f"zenix-service starting on {args.host}:{args.port}")
    print(f"Hostname: {ServiceHandler.hostname}")
    print(f"Skills: {[s['name'] for s in ServiceHandler.skills_cache]}")

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down...")
    finally:
        pid_file.unlink(missing_ok=True)


if __name__ == "__main__":
    main()
