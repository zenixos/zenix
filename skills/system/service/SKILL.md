---
name: service
description: Expose skills as network services on Tailscale with device/user auth.
---

# Service

Expose any zenix skill as an HTTP service on Tailscale network with two-layer authentication:
- **Service layer**: Device + User access control
- **Skill layer**: User permissions and data isolation

## Quick Start

```bash
# Server side - start service daemon
zenix service start

# Check status
zenix service status

# Client side - discover services
zenix service scan

# List cached services
zenix service list

# Use remote skill transparently
zenix wechat search "hello"  # auto-routes if not local
```

## Architecture

```
CLIENT (macbook-pro)              SERVER (asus-wsl-ubuntu)
────────────────────              ──────────────────────────
zenix wechat search               zenix-service (:8900)
       │                                  │
       ▼                                  ▼
  Service Proxy ──── HTTP/JSON ───▶ Auth Layer
       │                                  │
       ▼                                  ▼
  Local Cache                       Skill Layer
  (hosts, latency,                       │
   accounts, timeout)                    ▼
                                  zenix wechat search
```

## Commands

### Server Side

```bash
zenix service start              # Start zenix-service daemon
zenix service stop               # Stop daemon
zenix service status             # Show running services + hosted skills
zenix service restart            # Restart daemon
```

### Client Side

```bash
zenix service scan               # Discover services from Tailscale peers
zenix service list               # Show cached services
zenix service ping <host>        # Test connectivity to a host
```

## Configuration

### Global Service ACL

Location: `skills/system/service/config/acl.yaml`

```yaml
services:
  wechat:
    port: 8900
    access:
      # AND: device AND user must match
      - device: macbook-pro
        user: zhengyishen@github

      # OR: any user on this device
      - device: imac
        user: "*"

      # OR: this user from any device
      - device: "*"
        user: admin@family
```

### Per-Skill Service Config

Location: `skills/<category>/<skill>/config/service.yaml`

```yaml
service:
  mode: aggregate           # aggregate | fastest
  timeout_ms: 5000          # default timeout

  commands:
    search:
      timeout_ms: 3000
    sync:
      timeout_ms: 60000
```

### Per-Skill User Permissions

Location: `skills/<category>/<skill>/config/users.yaml`

```yaml
users:
  zhengyishen@github:
    wechat_id: wxid_abc123
    commands: [search, read, sync, export]

  wife@github:
    wechat_id: wxid_def456
    commands: [search, read]
```

## Service Modes

| Mode | Description | Use Case |
|------|-------------|----------|
| **aggregate** | Call all hosts, merge results | User-scoped data (wechat, browser) |
| **fastest** | Route to lowest latency host | Stateless services (yt-transcript, agent) |

## Client Routing

```
zenix <skill> <command> [args]
       │
       ▼
  Is skill local? ──yes──▶ Run directly
       │ no
       ▼
  Load cache → get hosts
       │
       ├── Cache miss ──▶ Scan Tailscale peers
       │
       ▼
  Filter by mode:
       │
       ├── aggregate ──▶ Keep hosts where user in accounts[]
       │
       └── fastest ──▶ Keep all hosts
       │
       ▼
  Route:
       │
       ├── aggregate ──▶ Call ALL hosts, merge results
       │
       └── fastest ──▶ Call lowest latency host
```

## Output Examples

**Single host:**
```bash
$ zenix wechat search "hello"
[asus-wsl-ubuntu] Searching wechat...
Chat 1: Hello world
```

**Aggregate mode (multiple hosts):**
```bash
$ zenix browser history "github"
[macbook-pro] Searching...
[asus-wsl-ubuntu] Searching...
github.com/anthropics - 2h ago
github.com/user/repo - 1d ago
```

**Timeout/partial results:**
```bash
$ zenix wechat search "hello"
[warn] imac timed out (3000ms), results may be incomplete
[asus-wsl-ubuntu] Results:
Chat 1: Hello world
```

## Design Decisions

| Decision | Choice | Reason |
|----------|--------|--------|
| Network | Tailscale only | Already authenticated, no public exposure |
| Discovery | Decentralized | No single point of failure, peer scan |
| Server | Python (MVP) | Available everywhere, can swap to Go/Bun |
| Service auth | Device + User | Flexible AND/OR config |
| Skill auth | Internal | Skill knows its data model |
| Response | JSON transport | Structured + CLI display |
| Timeout | Per-command | Server knows what's normal |
| Local | No daemon | Just use CLI directly |

## API Endpoints

### GET /health

Health check endpoint.

```json
{"status": "ok", "host": "asus-wsl-ubuntu"}
```

### GET /services

List hosted skills.

```json
{
  "host": "asus-wsl-ubuntu",
  "port": 8900,
  "skills": [
    {
      "name": "wechat",
      "mode": "aggregate",
      "accounts": ["zhengyishen@github", "wife@github"],
      "commands": {
        "search": {"timeout_ms": 3000},
        "sync": {"timeout_ms": 60000}
      }
    }
  ]
}
```

### POST /{skill}/{command}

Execute a skill command.

**Request:**
```json
{
  "args": ["arg1", "arg2"],
  "flags": {"verbose": true}
}
```

**Response:**
```json
{
  "ok": true,
  "exit_code": 0,
  "stdout": "result output",
  "stderr": "",
  "duration_ms": 45,
  "host": "asus-wsl-ubuntu"
}
```

## HTTP Status Codes

| Code | Meaning |
|------|---------|
| 200 | Success (skill ran, check exit_code) |
| 403 | Device/user/command not allowed |
| 404 | Skill or command not found |
| 500 | Server error |

## Cache

Location: `$ZENIX_SERVICE_DATA/cache/services.yaml` (typically `~/.zenix/data/service/cache/`)

Contains discovered services with:
- Host latency
- Available accounts
- Per-command timeouts

Cache is refreshed on:
- Miss (skill not found)
- Manual `zenix service scan`

## Requirements

- Tailscale installed and connected
- Python 3.8+ (for HTTP server)
- Skills with `config/service.yaml` to be exposed
