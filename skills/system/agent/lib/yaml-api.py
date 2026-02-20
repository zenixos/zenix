#!/usr/bin/env python3
"""
yaml-api.py - Direct API call with YAML session context

Usage:
    yaml-api.py --session <full-id> --framework <fw> "prompt"

Reads YAML session memory, converts to API messages, calls Anthropic API.
"""

import argparse
import json
import os
import sys
import urllib.request
import urllib.error

def load_yaml_messages(yaml_path):
    """Parse YAML session file into API messages (simple parser, no PyYAML needed)."""
    messages = []
    current_role = None
    current_content = ""
    in_messages = False

    with open(yaml_path) as f:
        for line in f:
            # Detect messages: block
            if line.rstrip() == "messages:":
                in_messages = True
                continue
            if not in_messages:
                continue

            # New message entry: - role: user/assistant
            if line.startswith("- role: "):
                # Save previous message
                if current_role and current_content.strip():
                    messages.append({"role": current_role, "content": current_content.strip()})
                current_role = line.split("- role: ")[1].strip()
                current_content = ""
                continue

            # Skip non-text content (thinking blocks, signatures, timestamps, etc.)
            stripped = line.strip()
            if stripped.startswith("ts:") or stripped.startswith("signature:"):
                continue
            if stripped.startswith("- type: thinking"):
                current_role = None  # skip thinking blocks
                continue
            if stripped.startswith("- type: text"):
                continue
            if stripped == "content:":
                continue

            # Accumulate text content
            if current_role and stripped:
                # Handle YAML multiline: strip leading "text: " or continuation indent
                text = stripped
                if text.startswith("text: "):
                    text = text[6:]
                # Remove YAML quoting
                if text.startswith("'") and text.endswith("'"):
                    text = text[1:-1].replace("''", "'")
                elif text.startswith('"') and text.endswith('"'):
                    text = text[1:-1]
                if current_content:
                    current_content += "\n"
                current_content += text

    # Save last message
    if current_role and current_content.strip():
        messages.append({"role": current_role, "content": current_content.strip()})

    # Keep last 20 messages to stay within token limits
    return messages[-20:]


def call_api(messages, model, endpoint, token):
    """Call Anthropic Messages API."""
    headers = {
        "anthropic-version": "2023-06-01",
        "content-type": "application/json",
    }

    if token.startswith("sk-ant-oat"):
        headers["Authorization"] = f"Bearer {token}"
        headers["anthropic-beta"] = "oauth-2025-04-20"
    else:
        headers["x-api-key"] = token

    body = json.dumps({
        "model": model,
        "max_tokens": 4096,
        "messages": messages,
    }).encode()

    req = urllib.request.Request(endpoint, data=body, headers=headers)
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read())
            for block in data.get("content", []):
                if block.get("type") == "text":
                    print(block.get("text", ""))
    except urllib.error.HTTPError as e:
        error_body = e.read().decode()
        try:
            err = json.loads(error_body)
            print(f"Error: {err.get('error', {}).get('message', error_body)}", file=sys.stderr)
        except json.JSONDecodeError:
            print(f"Error ({e.code}): {error_body}", file=sys.stderr)
        sys.exit(1)


def main():
    parser = argparse.ArgumentParser(description="YAML session → API call")
    parser.add_argument("--session", required=True, help="Full session UUID")
    parser.add_argument("--framework", default="claude-code", help="Framework name")
    parser.add_argument("--model", default="claude-haiku-4-5-20251001", help="Model ID")
    parser.add_argument("prompt", help="User prompt")
    args = parser.parse_args()

    # Find YAML file
    memory_base = os.path.expanduser(
        os.environ.get("ZENIX_DATA", os.path.expanduser("~/.zenix/data"))
        + "/memory/sessions"
    )
    yaml_path = os.path.join(memory_base, args.framework, f"{args.session}.yaml")

    if not os.path.isfile(yaml_path):
        print(f"YAML not found: {yaml_path}", file=sys.stderr)
        sys.exit(1)

    # Load context and append new prompt
    messages = load_yaml_messages(yaml_path)
    messages.append({"role": "user", "content": args.prompt})

    # Resolve API token
    env_path = os.path.expanduser(os.environ.get("ZENIX_ROOT", "~/.zenix") + "/.env")
    if os.path.isfile(env_path):
        with open(env_path) as f:
            for line in f:
                line = line.strip()
                if "=" in line and not line.startswith("#"):
                    k, v = line.split("=", 1)
                    os.environ.setdefault(k.strip(), v.strip().strip("'\""))

    token = os.environ.get("ANTHROPIC_TOKEN") or os.environ.get("ANTHROPIC_API_KEY", "")
    if not token:
        print("Error: No API token. Set ANTHROPIC_TOKEN in ~/.zenix/.env", file=sys.stderr)
        sys.exit(1)

    # Call API
    endpoint = "https://api.anthropic.com/v1/messages"
    call_api(messages, args.model, endpoint, token)


if __name__ == "__main__":
    main()
