# Service Redesign Handoff

**Date:** 2026-02-27
**Context:** Complete redesign of zenix service permission model, network architecture, and plugin integration

---

## Table of Contents

1. [Initial Problem](#initial-problem)
2. [Architecture Exploration](#architecture-exploration)
3. [Technology Evaluation](#technology-evaluation)
4. [Final Architecture Decision](#final-architecture-decision)
5. [Complete System Design](#complete-system-design)
6. [Thought Process & Trade-offs](#thought-process--trade-offs)
7. [Next Steps](#next-steps)

---

## Initial Problem

### Request
"Help me redesign the service skill in my zenix system."

### Background Context
Zenix had an existing service system that:
- Allows skills to be exposed as HTTP services over Tailscale
- Has service discovery (scan peers, cache services)
- Has two-layer auth: global ACL + per-skill permissions
- Supports local/remote routing (run locally if available, else route to remote)

### Initial Concerns Raised

**Permission model was over-engineered:**
- Private Tailscale network already provides strong security boundary
- Service-level ACL (`config/acl.yaml`) adds complexity without clear benefit
- Desire for both private networks (user's devices) and public networks (skill sharing)

**Core questions:**
1. Should we have private and public networks?
2. Can we use Headscale (multiple networks)?
3. Can we avoid VPS dependency (decentralized coordination)?
4. How to handle certificate signing and revocation securely?

---

## Architecture Exploration

### Current System Analysis

**Key components discovered:**
```
system/service/
├── lib/
│   ├── service-config.nu      # Shared config constants
│   ├── service-scan.nu        # Peer discovery via Tailscale
│   ├── service-load.nu        # Local skill discovery
│   ├── service-server.nu      # HTTP handler (runs in http-nu)
│   ├── service-client.nu      # Remote invocation client
│   └── service-auth.nu        # Tailscale identity + ACL
├── start.nu / stop.nu / status.nu
├── config/acl.yaml            # Global service ACL (to be removed)
└── data/cache/services.yaml   # Discovered services cache
```

**Key insights:**
- Service discovery already works well (scan → cache → invoke)
- Two-layer auth is confusing (network ACL + service ACL)
- Local-first routing already implemented (check local, fallback to remote)
- Service modes (aggregate vs fastest) are useful patterns

### Permission Redesign Goals

**User's vision:**
1. **Private network** - User's own devices (laptop, phone, home server)
   - Should "just work" within user's tailnet
   - Trust by default (if you're on my network, you're trusted)

2. **Zenix public network** - Community skill sharing
   - Anyone can join to share/use skills
   - Still protected (not open internet, requires invitation)
   - Services accessible, but private device data isolated

3. **Certificate management**
   - How to onboard new users safely?
   - How to revoke malicious devices?
   - Who controls the CA (Certificate Authority)?

---

## Technology Evaluation

### Options Considered

#### Option 1: Two Tailnets (Tailscale/Headscale)
- Private tailnet: User's own Headscale or Tailscale account
- Public tailnet: Shared Headscale for zenix community

#### Option 2: Two Nebula Networks
- Private nebula: User's own CA
- Public nebula: Zenix community CA

#### Option 3: Single Network with ACL Tags
- One tailnet/nebula, use tags for isolation
- ACL controls: users can access own devices, everyone can access services

### Deep Dive: Nebula vs Tailscale/Headscale

**Nebula advantages:**
- No mandatory VPS (any node can be lighthouse)
- Multiple lighthouses for redundancy
- Offline CA (air-gapped security)
- Open source control plane

**Nebula disadvantages:**
- ❌ No Tailscale SSH (must use traditional SSH keys)
- ❌ No Tailscale Serve (manual HTTPS setup)
- ❌ No MagicDNS (must use IPs or manual DNS)
- ❌ **Critical: Revocation not guaranteed** (CRL distribution is eventual consistency)
- ❌ Worse NAT traversal (no DERP relay by default)

**Headscale advantages:**
- ✅ Centralized revocation (immediate, guaranteed)
- ✅ MagicDNS built-in
- ✅ Uses Tailscale's DERP (excellent NAT traversal)
- ✅ Battle-tested, maintained by community
- ✅ Can use Tailscale DERP servers (free)

**Headscale disadvantages:**
- ❌ Requires VPS (~$4/mo)
- ❌ No Tailscale SSH/Serve/Funnel (proprietary features)

### Key Technical Questions Answered

**Q: Can devices talk when Headscale is down?**

A: **YES**, with caveats:
- Existing P2P tunnels: ✅ Keep working (WireGuard is P2P)
- Cached peers: ✅ Can connect (using cached endpoints)
- Device roaming: ✅ Works via DERP relay (separate from control plane)
- New device joins: ❌ Can't join (needs Headscale)
- Service discovery: ⚠️ Uses cached peer list from Tailscale daemon

**Practical impact:** Headscale can be down for hours, existing network continues working.

**Q: What happens to revocation in Nebula if cache is stale?**

A: **Security is still enforced at network layer:**
- Application layer (zenix cache) may be stale → doesn't matter
- Network layer (WireGuard/Tailscale) enforces access control
- When device is kicked from Headscale:
  1. Headscale removes device from peer list (~60s propagation)
  2. All devices tear down tunnels to kicked device
  3. Kicked device cannot establish new tunnels (no valid keys)
- Even if zenix service cache has stale entry, connection will fail at network layer

**Nebula problem:** CRL (Certificate Revocation List) distribution is manual/eventual:
- Must distribute `ca.crl` to all nodes
- If one node doesn't update CRL, it still accepts revoked device
- No guarantee all nodes will update
- This is a **fundamental weakness** compared to Headscale

**Q: Can we use Tailscale's DERP with Headscale?**

A: **YES.** Headscale uses Tailscale's public DERP servers by default (free, no setup).

You only need private DERP if:
- Data sovereignty requirements
- Tailscale DERP blocked in your region
- Want 100% independence from Tailscale infrastructure

**Q: Will we miss Tailscale SSH and Serve with Headscale?**

A: **No, not for our use case:**

**Tailscale SSH:**
- Nice-to-have: Identity-based SSH (no key management)
- **Don't need it:** Zenix already has HTTP-based remote execution (`zenix service`)
- Traditional SSH with keys is acceptable for shell access

**Tailscale Serve:**
- Nice-to-have: Auto-HTTPS, friendly URLs
- **Don't need it:** HTTP is fine within encrypted WireGuard network (no HTTPS needed)
- Headscale has MagicDNS (friendly hostnames work)

**Tailscale Funnel:**
- Public exposure (share to internet)
- **Workaround:** Use Cloudflare Tunnel, ngrok, or similar if needed

### Decision Matrix

| Aspect | Tailscale | Headscale | Nebula (Single CA) | Nebula (Multi-sig) |
|--------|-----------|-----------|-------------------|-------------------|
| **Setup complexity** | Easy (OAuth) | Medium (VPS + authkeys) | Medium (CA + certs) | Hard (k-of-n signing) |
| **User onboarding** | OAuth ❌ | API authkeys ✅ | Manual cert signing | k maintainers sign |
| **Revocation speed** | Instant ✅ | Instant ✅ | Eventual ❌ | Eventual ❌ |
| **Revocation guaranteed** | Yes ✅ | Yes ✅ | No ❌ | No ❌ |
| **VPS required** | No (Tailscale cloud) | Yes ($4/mo) | No (lighthouse on any node) | No |
| **Cost** | Free (OSS) / $6/mo | $4/mo VPS | Free | Free |
| **MagicDNS** | Yes ✅ | Yes ✅ | No ❌ | No ❌ |
| **NAT traversal** | Excellent (DERP) | Excellent (uses Tailscale DERP) | Good (no relay) | Good (no relay) |
| **Trust model** | Trust Tailscale | Trust Headscale admin | Trust CA holder | Trust k-of-n maintainers |

---

## Final Architecture Decision

### Choice: Headscale with Single Network + ACL Tags

**Rationale:**

1. **Revocation is critical** - Need guaranteed, immediate device revocation
2. **Simplicity over cost** - $4/mo is acceptable for reliability
3. **No OAuth needed** - Headscale authkeys enable programmatic signup
4. **One network, ACL tags** - Simpler than managing two networks

### Architecture Overview

```
Single Headscale Instance (zenix public network)
  ├─ All users in same tailnet
  ├─ ACL tags isolate private devices: tag:user:alice@github.com
  ├─ Port 8900 open to all (services)
  └─ Users: alice@github.com, bob@github.com, charlie@github.com

User alice's devices:
  ├─ alice-macbook   (tag:user:alice@github.com, IP: 100.64.0.1)
  ├─ alice-phone     (tag:user:alice@github.com, IP: 100.64.0.2)
  └─ alice-server    (tag:user:alice@github.com, IP: 100.64.0.3)

ACL Rules:
  # Users can access their own devices (all ports)
  - src: [tag:user:alice@github.com]
    dst: [tag:user:alice@github.com:*]

  # Everyone can access port 8900 (zenix services)
  - src: [*]
    dst: [*:8900]
```

**This gives us:**
- ✅ Private network: User's devices isolated by tags
- ✅ Public services: Port 8900 accessible to all
- ✅ One network: Simpler management
- ✅ Programmable: API for signup/authkey generation

### Infrastructure

**What zenix project runs:**
- 1x Hetzner VPS ($4/mo) running Headscale
- Domain: `headscale.zenix.dev`
- Headscale database (user/device registry)

**What users need:**
- ❌ No VPS per user
- ❌ No manual Headscale setup
- ✅ Just: `zenix auth signup` → `zenix network join`

---

## Complete System Design

### Four Layers

```
┌─────────────────────────────────────┐
│ USER LAYER                          │
│ zenix wechat search "hello"         │
└─────────────────────────────────────┘
              ↓
┌─────────────────────────────────────┐
│ PLUGIN LAYER (Management)           │
│ • plugins.nuon (manifest)           │
│ • plugin/ directory                 │
│ • GitHub discovery                  │
└─────────────────────────────────────┘
              ↓
┌─────────────────────────────────────┐
│ SERVICE LAYER (Remote Execution)    │
│ • service-server.nu (:8900)         │
│ • service-client.nu                 │
│ • service-scan.nu (discovery)       │
│ • cache/services.yaml               │
└─────────────────────────────────────┘
              ↓
┌─────────────────────────────────────┐
│ NETWORK LAYER (Connectivity)        │
│ • Headscale (control plane)         │
│ • Tailscale (WireGuard tunnels)     │
│ • ACL (tag:user:* isolation)        │
└─────────────────────────────────────┘
              ↓
┌─────────────────────────────────────┐
│ AUTH LAYER (Identity)               │
│ • Zenix backend (user DB)           │
│ • Headscale (device registry)       │
│ • auth.json (local credentials)     │
└─────────────────────────────────────┘
```

### Complete Command Interface

**AUTH**
```bash
zenix auth signup --email <email>      # Create account
zenix auth signin --email <email>      # Sign in on new device
zenix auth export                      # Generate QR for device transfer
zenix auth import                      # Scan QR to import auth
zenix auth status                      # Show current user/auth state
```

**NETWORK**
```bash
zenix network join                     # Connect device to network
zenix network status                   # Show connection status
zenix network leave                    # Disconnect from network
```

**DEVICE**
```bash
zenix device add --name <name>         # Add another device (same user)
zenix device list                      # List your devices
zenix device remove --name <name>      # Remove device from network
```

**PLUGIN**
```bash
zenix plugin add <repo> [--local]      # Install plugin
zenix plugin remove <name>             # Uninstall plugin
zenix plugin sync                      # Reconcile plugins.nuon ↔ plugin/
zenix plugin list                      # Show installed plugins
zenix plugin search [query]            # Search GitHub
zenix plugin available                 # Show: local + network + GitHub
zenix plugin update [name]             # Update plugin(s)
```

**SERVICE**
```bash
zenix service scan                     # Discover services on network
zenix service list                     # Show cached services
zenix service status                   # Show local service server status
zenix service start                    # Start local service server
zenix service stop                     # Stop local service server
```

**SKILL EXECUTION**
```bash
zenix <skill> <command> [...args]      # Run skill (auto-resolves local/remote)
zenix list                             # List all available skills
```

### Key Behaviors

**Auto-resolution priority:**
```
zenix wechat search "hello"
  ↓
1. Check local: plugin/wechat/ exists? → Run locally (fastest)
2. Check cache: wechat in services.yaml? → Route to remote
3. Check manifest: wechat in plugins.nuon? → Auto-install if local:true
4. Check GitHub: Search topic:zenix-plugin → Offer to install
5. Error: Not found
```

**Plugin types:**
```nuon
# plugins.nuon
[
  # Local-first: Always installed, work offline
  {name: work, repo: "zhengyishen/zenix-work", local: true}
  {name: memory, repo: "zhengyishen/zenix-memory", local: true}

  # Network-first: Use from network, only install if needed
  {name: agent, repo: "someone/zenix-agent", local: false}
]
```

**Service publishing:**
- Automatic when plugin has `config/service.yaml`
- HTTP server starts on `:8900`
- Other devices discover via `zenix service scan`
- Results cached in `data/service/cache/services.yaml`

**Access control:**

**Layer 1: Network (Headscale ACL)**
```yaml
# Tag-based device isolation
- src: [tag:user:alice@github.com]
  dst: [tag:user:alice@github.com:*]  # Alice → Alice's devices: ALL ports

# Service port open to all
- src: [*]
  dst: [*:8900]  # Anyone → Anyone's services: Only :8900
```

**Layer 2: Service (per-skill users.yaml)**
```yaml
# plugin/wechat/config/users.yaml
users:
  alice@github.com:
    wechat_id: wxid_alice123
    commands: [search, read]  # Alice can search and read

  bob@github.com:
    commands: [search]  # Bob can only search
```

**Flow:**
```
Alice → Bob's laptop:8900/wechat/search
  ↓
1. Network layer: ✅ Port 8900 allowed (ACL)
2. Service identifies: Request from alice@github.com
3. Service checks users.yaml: Can alice run 'search'?
4. ✅ Execute or ❌ 403 Forbidden
```

### Data Files

**Local (per device):**
```
~/.config/zenix/auth.json
  {email, user_id, authkey, created}

~/zenix/plugins.nuon
  [{name, repo, local}, ...]

~/zenix/plugin/*/
  Cloned plugin repos

~/zenix/data/service/cache/services.yaml
  {scanned_at, services: {skill: {hosts: {...}}}}

~/zenix/data/service/server.pid
  12345
```

**Remote (zenix backend):**
```
Database:
  users: {email, user_id, created}
  devices: {user_id, name, headscale_node_id}
  audit_log: {action, user, timestamp}
```

**Remote (Headscale):**
```
Database:
  users: {email, tags}
  nodes: {device_id, IP, keys, tags}
  preauth_keys: {key, user, used}

Config:
  ACL rules (tag-based + port-based)
```

### Complete User Journey

**1. Signup**
```bash
zenix auth signup --email alice@github.com
  ↓
1. POST /auth/signup to zenix backend
2. Backend creates user in DB (user_id: uuid)
3. Backend calls: headscale users create alice@github.com
4. Backend calls: headscale preauthkeys create --user alice@github.com
5. Backend returns: {email, user_id, authkey}
6. CLI saves to: ~/.config/zenix/auth.json
```

**2. Network join**
```bash
zenix network join
  ↓
1. Read authkey from ~/.config/zenix/auth.json
2. Install tailscale (if not installed)
3. Run: tailscale up --authkey <key> --login-server headscale.zenix.dev --advertise-tags tag:user:alice@github.com
4. Tailscale connects to Headscale
5. Headscale assigns IP: 100.64.0.42
6. WireGuard tunnels establish
```

**3. Plugin add**
```bash
zenix plugin add zhengyishen/zenix-wechat --local
  ↓
1. Append to plugins.nuon: {name: wechat, repo: "...", local: true}
2. Clone: git clone https://github.com/zhengyishen/zenix-wechat plugin/wechat
3. Create symlink: plugin/wechat/data → ~/zenix/data/wechat
4. Run: zenix sync (regenerate mod.nu/env.nu)
5. Check: config/service.yaml exists?
6. If yes: Auto-start service server
```

**4. Service start (automatic)**
```bash
# After plugin add with service.yaml
Service server starts:
  ↓
1. Find all plugins with config/service.yaml
2. Load service configs
3. Start: http-nu :8900 lib/service-server.nu
4. Server listens on :8900
5. Save PID to: data/service/server.pid
```

**5. Service discovery**
```bash
zenix service scan
  ↓
1. Query: tailscale status --json → get peer list
2. For each peer: GET http://<peer>:8900/services (3s timeout)
3. Measure latency
4. Collect responses: {host, skills: [...]}
5. Merge by skill name across hosts
6. Save to: data/service/cache/services.yaml
```

**6. Skill execution**
```bash
zenix wechat search "hello"
  ↓
1. Check local: plugin/wechat/search.nu exists?
   YES → Execute locally (done)
   NO → Continue

2. Load service cache: data/service/cache/services.yaml
3. Find wechat skill: hosts = [alice-macbook, bob-desktop]

4. Filter by access:
   - Get current user: alice@github.com
   - Check users.yaml for each host
   - alice-macbook: accounts=[alice] → ✅ accessible
   - bob-desktop: accounts=[bob] → ❌ skip

5. Choose by mode:
   - Mode: aggregate → Use ALL accessible hosts
   - Mode: fastest → Sort by latency, pick first

6. Invoke remote:
   POST http://alice-macbook:8900/wechat/search
   Body: {"args": ["hello"]}

7. Remote execution (on alice-macbook):
   - service-server.nu receives request
   - Identifies caller via Tailscale whois
   - Checks ACL: Can caller run this command?
   - Executes: zenix run wechat search "hello"
   - Returns: {ok: true, stdout: "...", duration_ms: 234}

8. Display result:
   [alice-macbook] <results>
```

---

## Thought Process & Trade-offs

### Why Not Nebula?

**Initial appeal:**
- Decentralized (no mandatory VPS)
- Offline CA (maximum security)
- Multiple lighthouses (redundancy)

**Deal-breakers:**
1. **Revocation is not guaranteed**
   - CRL distribution is manual/eventual
   - If one node doesn't update, network is compromised
   - Headscale revocation is immediate and enforced

2. **Worse user experience**
   - No MagicDNS (must use IPs)
   - Manual cert signing (slower onboarding)
   - More operational complexity

3. **NAT traversal less reliable**
   - No DERP relay by default
   - ~10-20% more connection failures vs Tailscale/Headscale

**Conclusion:** Security guarantees > avoiding $4/mo VPS cost

### Why Single Network Instead of Two?

**Considered:** Private tailnet (per user) + Public tailnet (shared)

**Problems:**
1. Users run two tailscale instances (complex)
2. Two sets of IPs to manage
3. Routing between networks unclear
4. More moving parts = more failure modes

**Solution:** One network, ACL tags for isolation

**Benefits:**
- Simpler mental model
- Single tailscale daemon
- Single IP address per device
- ACL clearly separates private vs service access

### Why Headscale Not Tailscale?

**Tailscale advantages:**
- Easier (managed service)
- SSH/Serve/Funnel features
- Better support

**Headscale advantages:**
- ✅ **Programmable authkeys** (no OAuth popup)
- ✅ Self-hosted (data sovereignty)
- ✅ Free (vs $6-48/mo for Tailscale team plan)
- ✅ Open source (can audit/fork)

**Missing features from Tailscale:**
- SSH → Don't need (have zenix service for remote execution)
- Serve → Don't need (HTTP fine within WireGuard tunnel)
- Funnel → Can use Cloudflare Tunnel if needed

**Conclusion:** Headscale gives us programmable onboarding without OAuth, which is critical for `zenix auth signup` automation.

### Why Keep Service-Level ACL?

**Initially considered removing it** (trust network by default)

**Kept it because:**
1. **Multi-user skills** need per-user data mapping
   - Example: wechat skill has multiple users' WeChat accounts
   - `users.yaml` maps: user → wechat_id

2. **Command-level permissions** are useful
   - Some users can read/write, others read-only
   - Fine-grained control at command level

3. **Audit trail**
   - Who ran what command when
   - Useful for debugging and security

**But simplified:**
- Removed global ACL (`config/acl.yaml`)
- Kept per-skill `users.yaml` (has actual use cases)
- Made it **allow-by-default** (no users.yaml = everyone allowed)

### Why Plugin Management Matters

**Initially just discussed services**

**Realized plugins are the core:**
- Services are just "plugins with HTTP endpoints"
- Plugin discovery (GitHub) enables community ecosystem
- `local: true` flag solves offline vs network trade-off
- Declarative manifest (`plugins.nuon`) is source of truth

**Integration:**
- Plugin with `service.yaml` → Auto-published
- Plugin discovery → Informs which services exist
- Network enables using others' plugins without installing

### Key Design Principles

1. **Local-first, network-fallback**
   - Always prefer local execution (fastest, offline-capable)
   - Network is for skills you don't have installed
   - Cache enables graceful degradation

2. **Zero-config after signup**
   - `zenix auth signup` → done
   - Plugins auto-discovered (GitHub)
   - Services auto-published (if service.yaml exists)
   - Network auto-routes (local vs remote transparent)

3. **Progressive enhancement**
   - Works offline (local skills)
   - Works on network (remote skills)
   - Works with GitHub (community plugins)
   - Each layer adds capability, none required

4. **Security by default, convenience by design**
   - Network layer enforces isolation (ACL tags)
   - Service layer adds fine-grained control (users.yaml)
   - But: Allow-by-default within your trust boundary
   - Revocation is immediate (Headscale)

5. **Declarative > imperative**
   - `plugins.nuon` declares desired state
   - `zenix plugin sync` reconciles
   - Git-like workflow (add/remove/sync)

---

## Next Steps

### Phase 1: Backend + Headscale Setup

**Backend API:**
- [ ] Create user signup endpoint: `POST /auth/signup`
- [ ] Integrate with Headscale API (user creation, authkey generation)
- [ ] Database schema: users, devices, audit_log
- [ ] Rate limiting, email verification

**Headscale:**
- [ ] Deploy Headscale on Hetzner VPS
- [ ] Configure ACL rules (tag-based isolation + port 8900)
- [ ] Setup MagicDNS (domain: `headscale.zenix.dev`)
- [ ] Backup strategy for Headscale database

### Phase 2: Auth Commands

- [ ] Implement `zenix auth signup` (calls backend API)
- [ ] Implement `zenix auth signin` (email verification)
- [ ] Implement `zenix auth export/import` (QR code transfer)
- [ ] Implement `zenix auth status` (show current user)
- [ ] Store credentials in `~/.config/zenix/auth.json`

### Phase 3: Network Commands

- [ ] Implement `zenix network join` (tailscale up with authkey)
- [ ] Implement `zenix network status` (show IP, devices, network stats)
- [ ] Implement `zenix network leave` (tailscale down)
- [ ] Auto-install tailscale if not present

### Phase 4: Plugin System

- [ ] Create `plugins.nuon` schema
- [ ] Implement `zenix plugin add` (append to manifest, clone if --local)
- [ ] Implement `zenix plugin remove` (remove from manifest, delete dir)
- [ ] Implement `zenix plugin sync` (reconcile manifest ↔ plugin/)
- [ ] Implement `zenix plugin list` (show status: installed/missing)
- [ ] Implement `zenix plugin search` (GitHub API query)
- [ ] Implement `zenix plugin available` (combined view)
- [ ] Update `zenix sync` to integrate plugin reconciliation

### Phase 5: Service Updates

- [ ] Remove global ACL (`config/acl.yaml`)
- [ ] Update `service-auth.nu` (remove ACL check, keep users.yaml check)
- [ ] Update `service-server.nu` (include plugin metadata in /services response)
- [ ] Auto-start service server when plugin with service.yaml is added
- [ ] Update service cache format (include plugin repo/version)

### Phase 6: Integration

- [ ] Update `zenix run` to check plugins.nuon (auto-install if local:true)
- [ ] Add plugin suggestion on skill not found
- [ ] Integrate plugin discovery with service discovery
- [ ] Add background service scan (refresh cache periodically)

### Phase 7: Documentation

- [ ] Update SKILL.md (remove native tier, add plugin concepts)
- [ ] Create PLUGIN.md (how to create/publish plugins)
- [ ] Create NETWORK.md (architecture, ACL rules, troubleshooting)
- [ ] Update README with new onboarding flow

### Phase 8: Community

- [ ] Create example plugins with `topic:zenix-plugin`
- [ ] Setup GitHub org for official plugins
- [ ] Create plugin template repo
- [ ] Open source headscale config (for transparency)

---

## Open Questions

1. **Email verification:** Use magic links or verification codes?
2. **Rate limiting:** How many signups per IP per day?
3. **Plugin versioning:** How to handle incompatible plugin versions?
4. **Service compatibility:** Should service check plugin version before invoking?
5. **Background sync:** Auto-refresh service cache every N minutes?
6. **Plugin namespace:** Require `zenix-` prefix or allow any name?
7. **Headscale HA:** Do we need multi-region Headscale eventually?
8. **Cost sharing:** How to fund Headscale VPS? (donations, sponsorship)

---

## Migration from Current System

### For Existing Users

**Current state:**
- Users have Tailscale or Headscale already
- Skills installed in `native/` and `plugin/`
- Service ACL in `config/acl.yaml`

**Migration steps:**

1. **Move native/ → plugin/**
   ```bash
   jj mv native/browser plugin/browser
   jj mv native/mark plugin/mark
   jj mv native/memory plugin/memory
   jj mv native/work plugin/work
   rmdir native/
   ```

2. **Create plugins.nuon**
   ```nuon
   [
     {name: browser, repo: "zhengyishen/zenix-browser", local: true}
     {name: mark, repo: "zhengyishen/zenix-mark", local: true}
     {name: memory, repo: "zhengyishen/zenix-memory", local: true}
     {name: work, repo: "zhengyishen/zenix-work", local: true}
   ]
   ```

3. **Update .gitignore**
   ```gitignore
   /plugin/**
   !/plugin/.gitkeep
   ```

4. **Remove service ACL**
   ```bash
   rm system/service/config/acl.yaml
   ```

5. **Update env.nu**
   - Remove `native` from NU_LIB_DIRS

6. **Migrate to zenix network** (optional)
   - If currently on personal Tailscale: Can stay or migrate
   - If want zenix public network: `zenix auth signup` → `zenix network join`

---

## Resources

### Documentation
- [Headscale docs](https://headscale.net/)
- [Tailscale docs](https://tailscale.com/kb/)
- [Nebula docs](https://nebula.defined.net/docs/) (for comparison)

### Code References
- Current service implementation: `system/service/`
- Plugin system design doc: (in project repo, referenced in conversation)
- CLAUDE.md: User's private instructions (jj workflow, workspace rules)

### Related Conversations
- Service redesign discussion (this document)
- Plugin system migration plan (referenced)

---

## Glossary

**Headscale:** Self-hosted coordination server for Tailscale (open source)

**Tailscale:** VPN mesh network built on WireGuard (managed or self-hosted)

**WireGuard:** Modern VPN protocol (kernel-level, fast, secure)

**DERP:** Designated Encrypted Relay for Packets (Tailscale's relay protocol for NAT traversal)

**MagicDNS:** Automatic hostname resolution within tailnet (alice-macbook instead of 100.64.0.1)

**ACL (Access Control List):** Rules defining who can access what in the network

**Lighthouse:** Nebula's peer discovery node (helps nodes find each other)

**CA (Certificate Authority):** Entity that signs certificates (in Nebula, proves node identity)

**CRL (Certificate Revocation List):** List of revoked certificates (in Nebula, blocks access)

**P2P (Peer-to-Peer):** Direct connection between devices (no server in between)

**NAT (Network Address Translation):** Router feature that makes P2P connections difficult

**Aggregate mode:** Service mode that calls ALL accessible hosts and merges results

**Fastest mode:** Service mode that calls only the lowest-latency host

**local: true:** Plugin flag meaning "always install locally, don't rely on network"

---

**End of Handoff**

For questions or clarification, reference this document and the original conversation transcript.
