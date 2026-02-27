# Service Architecture Audit

## Current State vs. Target Architecture

### Current Implementation (Tailscale-based)

**Files:**
- `service-server.nu` - HTTP server with auth checks
- `service-client.nu` - Client routing with user resolution
- `service-scan.nu` - Tailscale peer discovery
- `service-auth.nu` - Two-layer ACL (device+user, command permissions)
- `service-load.nu` - Local skill scanner
- `service-config.nu` - Configuration constants
- `acl.yaml` - Global service ACL
- `service.yaml` (per-skill) - Mode, timeout, commands, accounts
- `users.yaml` (per-skill) - User permissions and data isolation

**Auth Flow:**
```
Request → parse-route → check-access (acl.yaml) → check-command (users.yaml) → execute
```

**Discovery:**
```
Client → tailscale status --json → scan peers → http get /services → cache
```

---

## ❌ REDUNDANT (Remove)

### 1. Two-Layer ACL System
**Files to remove/simplify:**
- `service-auth.nu` - `check-access()`, `check-command()`
- `config/acl.yaml` - Global device+user ACL
- `users.yaml` examples and logic

**Reason:**
- Private mesh = trusted by default (network layer handles identity)
- Command-level permissions add complexity without value
- If skill needs data isolation, handle in skill logic (not framework)

**Impact:**
- Auth flow becomes: Request → parse-route → execute
- Trust network layer's identity assertion
- Skills can optionally check `$identity.user` if needed

### 2. Tailscale-Specific Logic
**Files to refactor:**
- `service-scan.nu` - `get-peers()` uses `tailscale status`
- `service-auth.nu` - `get-identity()` uses `tailscale whois`
- `service-client.nu` - `get-current-user()` uses `tailscale status`

**Reason:**
- Tight coupling to Tailscale prevents libp2p migration
- Need network-agnostic abstraction

**Replacement:**
- Network layer provides: peer list, identity, hostname
- Service layer just consumes this via abstract interface

### 3. "Accounts" Field in Service Config
**Current:**
```yaml
service:
  mode: aggregate
```

**In scan response:**
```json
{
  "skills": [
    {"name": "wechat", "accounts": ["user1@github", "user2@github"]}
  ]
}
```

**Reason for removal:**
- Assumes user-scoped data isolation
- If private mesh, everyone is trusted
- If public marketplace, Zenix Hub handles this

**Impact:**
- `service-load.nu` line 11-13: Remove accounts loading
- `service-scan.nu` line 21: Remove accounts from probe response
- `service-client.nu` line 24-26: Remove account filtering in `resolve-hosts()`

---

## 🔄 NEEDS REFACTORING (Move to network layer)

### 1. Peer Discovery
**Current:** `service-scan.nu`
- Hardcoded to Tailscale
- Probes `/services` endpoint
- Builds cache of hosts + skills

**Target:** Move to **zenix network** layer
- Abstract peer source (LAN mDNS or MESH libp2p)
- Return: `[{peer_id, hostname, latency_ms, skills: []}]`
- Service layer consumes this via network API

### 2. Identity Resolution
**Current:** `service-auth.nu` - `get-identity()`, `get-hostname()`
- Uses `tailscale whois` for caller identity
- Uses `tailscale status` for self hostname

**Target:** Move to **zenix network** layer
- Network layer provides: `get-peer-identity(peer_id)`
- Returns: `{peer_id, hostname, user_id, authenticated: bool}`
- Service layer trusts this without re-checking

### 3. Client User Resolution
**Current:** `service-client.nu` - `get-current-user()`
```nushell
try { ^tailscale status --json | ... } catch { $env.USER? }
```

**Target:** Network layer provides self identity
- `network get-self` → `{peer_id, user_id}`
- Client includes this in request headers

---

## ✅ KEEP (Core service functionality)

### 1. HTTP Server
**File:** `service-server.nu`
- Keep: Request handling, routing, execution, logging
- Remove: `check-auth()` call (line 24-26)
- Simplify: Trust `$req.remote_ip` → network layer identity

### 2. Skill Execution
**File:** `service-server.nu` - `execute()`
- Perfect as-is: Calls `zenix run --timeout`
- Returns: `{ok, stdout, stderr, duration_ms, host}`

### 3. Local Skill Scanner
**File:** `service-load.nu`
- Keep: Scanning `config/service.yaml`
- Remove: `accounts` loading (line 11-13)
- Keep: `mode`, `timeout_ms`, `commands`

### 4. Client Routing
**File:** `service-client.nu`
- Keep: `resolve-skill()` (cache lookup + refresh)
- Keep: `resolve-hosts()` (mode-based host selection)
- Remove: Account filtering (line 24-26)
- Keep: `invoke-host()`, `format-result()`

### 5. Commands
- ✅ `start.nu` - Start HTTP server
- ✅ `stop.nu` - Stop HTTP server
- ✅ `status.nu` - Show running services
- ✅ `restart.nu` - Restart server
- ✅ `list.nu` - Show cached services
- ✅ `scan.nu` - Refresh cache (but delegate to network layer)
- ✅ `ping.nu` - Test connectivity

### 6. Configuration
**File:** `service-config.nu`
- Keep all (PORT, paths, etc.)

---

## 🆕 MISSING (Need to add)

### 1. Network Layer Abstraction
**New module:** `system/network/`

**API:**
```nushell
# Discovery
network discover                 # Returns [{peer_id, hostname, skills, latency_ms}]
network get-peers                # Returns [peer_id]

# Identity
network get-self                 # Returns {peer_id, user_id, hostname}
network get-peer <peer_id>       # Returns {peer_id, user_id, hostname, authenticated}

# Connectivity
network dial <peer_id>           # Returns {endpoint, protocol} for HTTP connection
network latency <peer_id>        # Returns latency_ms
```

**Backends:**
- `network/tailscale/` - Current implementation (Tailscale whois + status)
- `network/libp2p/` - Future (libp2p daemon via HTTP API)
- `network/lan/` - LAN-only (mDNS + localhost)

### 2. Service-Network Integration
**Modified files:**
- `service-scan.nu` - Call `network discover` instead of `tailscale status`
- `service-auth.nu` - Call `network get-peer` instead of `tailscale whois`
- `service-client.nu` - Call `network get-self` instead of `tailscale status`

### 3. LAN Discovery (mDNS)
**New:** `system/network/lan/`
- Broadcast service via mDNS (dns-sd)
- Discover local peers
- No internet required

### 4. MESH P2P (libp2p)
**New:** `system/network/mesh/`
- libp2p daemon wrapper
- Gossip-based discovery
- NAT traversal
- Relay fallback

---

## Migration Plan

### Phase 1: Extract Network Layer (1 week)
1. Create `system/network/mod.nu` with abstract API
2. Implement `system/network/tailscale/` (current logic)
3. Refactor service-{scan,auth,client}.nu to use network API
4. Remove ACL system (acl.yaml, check-access, check-command)
5. Remove accounts field from service configs

### Phase 2: Add LAN Support (1 week)
1. Implement `system/network/lan/` (mDNS)
2. Add `network select <backend>` command
3. Test service on LAN without Tailscale

### Phase 3: Add MESH Support (2-4 weeks)
1. Set up libp2p daemon (Go)
2. Implement `system/network/mesh/` (libp2p HTTP API client)
3. Test NAT traversal and relay
4. Combine LAN + MESH discovery

### Phase 4: Deprecate Tailscale (optional)
1. Switch default backend to libp2p
2. Keep Tailscale backend for compatibility
3. Document migration path

---

## Summary

| Category | Count | Examples |
|----------|-------|----------|
| **Remove** | 5 | acl.yaml, check-access, accounts field |
| **Refactor** | 3 | service-scan, service-auth, service-client |
| **Keep** | 6 | service-server, service-load, commands |
| **Add** | 4 | network layer, LAN discovery, MESH P2P |

**Key Insight:** Current implementation is ~80% correct, just too Tailscale-specific and over-engineered on auth. Clean separation into service (execution) + network (discovery/identity) makes it extensible for libp2p.
