# Zenix Services Architecture

Skills as network services — run skills on specific machines, access from anywhere.

## Problem

Some skills must run on specific platforms:

| Skill | Requires | Reason |
|-------|----------|--------|
| wechat | Windows | DLL + memory extraction for key decryption |
| (future) | macOS | Apple-specific APIs |

**Current workaround (wechat):**
```
Windows (wechat.py) → E:/wechat-data (files) → SMB mount → macOS reads
```

Problems: SMB flaky, manual sync, no real-time access.

**Desired:**
```
macOS: zenix wechat search "keyword"
         ↓ HTTP
Windows: wechat-service → returns results directly
```

---

## Design

### Core Insight

A skill is already a CLI: `zenix <skill> <command> [args]`

To make it a service:
1. **Server**: Wrap CLI in HTTP endpoint
2. **Client**: Proxy CLI calls to remote
3. **Discovery**: Config maps skill → host

The skill itself doesn't change — service layer is transparent.

---

## Command: `zenix service`

```bash
# Server side (on Windows)
zenix service start             # Start HTTP daemon
zenix service stop              # Stop daemon
zenix service status            # List exposed skills

# Client side (on macOS)
zenix service add wechat windows-pc    # Register remote skill
zenix service remove wechat            # Unregister

# Usage (transparent - auto-proxies)
zenix wechat search "keyword"
```

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│  macOS (client)                                             │
│                                                             │
│  zenix wechat search "foo"                                  │
│       │                                                     │
│       ▼                                                     │
│  ┌─────────────────┐                                        │
│  │ zenix dispatcher │                                       │
│  │                 │                                        │
│  │ 1. Check local  │ ──► Not found                          │
│  │ 2. Check remote │ ──► Found: wechat@windows-pc           │
│  │ 3. Proxy call   │                                        │
│  └────────┬────────┘                                        │
│           │ HTTP POST                                       │
└───────────┼─────────────────────────────────────────────────┘
            │
            ▼  Tailscale network
┌───────────┼─────────────────────────────────────────────────┐
│  Windows PC (server)                                        │
│           │                                                 │
│  ┌────────▼────────┐                                        │
│  │ zenix-service   │  (port 9876)                           │
│  │                 │                                        │
│  │ POST /wechat    │                                        │
│  │ {cmd, args}     │                                        │
│  └────────┬────────┘                                        │
│           │                                                 │
│           ▼                                                 │
│  zenix wechat search "foo"  (local execution)               │
│           │                                                 │
│           ▼                                                 │
│  Return JSON result                                         │
└─────────────────────────────────────────────────────────────┘
```

---

## Protocol: HTTP + JSON

```
POST http://windows-pc:9876/skill/wechat
Content-Type: application/json

{
  "command": "search",
  "args": ["keyword"],
  "stdin": null
}

Response:
{
  "exit_code": 0,
  "stdout": "...",
  "stderr": ""
}
```

Why HTTP:
- Works everywhere (Windows, macOS, Linux)
- Easy to debug (curl)
- Tailscale handles auth via ACLs
- No complex dependencies

---

## Discovery: Config-based

```yaml
# ~/.zenix/config/services.yaml
remotes:
  windows-pc: 100.x.x.x    # Or Tailscale MagicDNS hostname
  imac: 100.y.y.y

skills:
  wechat: windows-pc       # wechat lives on windows-pc
  # local skills omitted - run locally by default
```

Why not auto-discovery:
- Explicit is safer
- No mDNS complexity
- Tailscale already gives stable IPs/hostnames

---

## Transparent Proxying

Modify `zenix` dispatcher:

```bash
route_skill() {
    skill_name=$1

    # 1. Local skill exists?
    if skill_exists_locally "$skill_name"; then
        run_locally "$@"
        return
    fi

    # 2. Remote skill registered?
    remote_host=$(get_remote_host "$skill_name")
    if [[ -n "$remote_host" ]]; then
        proxy_to_remote "$remote_host" "$@"
        return
    fi

    # 3. Not found
    error "Skill not found: $skill_name"
}
```

---

## Server: Single Daemon

One service daemon hosts all local skills:

```bash
zenix service start          # Start daemon on port 9876
zenix service status         # Show exposed skills
```

Why single daemon:
- One port to manage
- One process to monitor
- Skills are routes: `/skill/wechat`, `/skill/other`

---

## File Structure

```
~/.zenix/
├── config/
│   └── services.yaml       # Remote skill registry
├── skills/
│   └── system/
│       └── service/        # New skill
│           ├── SKILL.md
│           ├── run
│           ├── scripts/
│           │   ├── start.sh
│           │   ├── stop.sh
│           │   ├── status.sh
│           │   ├── add.sh
│           │   └── remove.sh
│           └── lib/
│               └── server.py   # HTTP server (cross-platform Python)
```

---

## Implementation Phases

| Phase | Scope | Effort |
|-------|-------|--------|
| **1. Server** | `zenix service start` — HTTP server wrapping local skills | 1 day |
| **2. Config** | `zenix service add/remove` — services.yaml management | 0.5 day |
| **3. Proxy** | Modify zenix dispatcher to check remotes first | 0.5 day |
| **4. Daemon** | Windows Task Scheduler / macOS launchd integration | 1 day |

---

## Open Questions

| Question | Options |
|----------|---------|
| **Auth** | Tailscale ACLs only? Add API key header? |
| **Streaming** | HTTP chunked? WebSocket for long-running commands? |
| **Binary data** | Base64 in JSON? Multipart? |
| **Offline** | Timeout + error message? Retry? |
| **Port** | Fixed 9876? Configurable? |

---

## Machines

| Machine | Role | Skills |
|---------|------|--------|
| Windows PC | Server | wechat |
| iMac | Server | (future macOS-specific) |
| MacBook | Client | calls remote skills |
