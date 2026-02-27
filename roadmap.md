# Zenix Roadmap

## Architecture Layers

### Zenix Service (Core)
**Skill execution engine** - runs on private mesh
- Skill execution (nu script.nu)
- Hook execution (SkillStart/End)
- HTTP server for remote invocation
- **No auth** - trusts network layer identity
- **No payment** - external concern

### Zenix Network (Connectivity)
**P2P mesh networking** - handles discovery and identity
- LAN: mDNS local discovery
- MESH: libp2p wide-area P2P
- Identity/authentication
- Private mesh management
- NAT traversal and relay

### Zenix Hub (Payment & Accounts)
**Separate service for public marketplace** - not required for private use
- User account management
- Credit balance and transactions
- Payment processing (Stripe)
- Gift card system
- $ZENIX token integration (Phase 3)

---

## Payment & Incentive System Evolution

**Note:** This applies to Zenix Hub (public marketplace), not required for private mesh users.

### Phase 1: Zenix Credits (Months 1-6)

**Non-tradeable prepaid system via Zenix Hub**

- Users create account on Zenix Hub (web portal)
- Purchase **Zenix Credits** upfront (e.g., $10 = 1000 credits)
- Credits deducted when consuming skills from public marketplace
- Credits earned when providing skills to others
- **Not tradeable** - cannot convert back to fiat
- No securities law implications (prepaid service, not investment)
- Simple tax treatment: income when earned, expense when purchased

**Gift Cards:**
- **Zenix Gift Cards** can be purchased and redeemed for credits
- Same non-tradeable properties as purchased credits

**Account System Requirements:**
- User registration and authentication (email/password, OAuth)
- Balance tracking (PostgreSQL)
- Transaction history
- API keys for private mesh integration (optional)

**Technical Stack:**
- Web portal (Next.js or similar)
- Stripe for payment processing
- PostgreSQL for balance/transactions
- REST API for service integration

**Purpose:**
- Validate product-market fit
- Build trust and usage patterns
- Avoid legal complexity while testing incentives
- **Separation:** Private mesh users can use Zenix Service without Zenix Hub

---

### Phase 2: Loyalty Rewards (Months 6-12)

**Bonus system for active Zenix Hub participants**

- Monthly loyalty bonuses based on contribution metrics:
  - Skills provided to public marketplace
  - Uptime/availability
  - Network participation
- Loyalty bonuses distributed as **Zenix Credits** (non-tradeable)
- Encourages network effects without financial speculation

**Integration Requirements:**
- Service layer reports usage metrics to Zenix Hub
- Zenix Hub tracks contribution history per account
- Automated bonus distribution

**Technical Stack:**
- Scheduled jobs analyzing contribution data
- Bonus calculation engine
- Email/notification system

**Purpose:**
- Incentivize network growth
- Reward early adopters
- Gather data for future token distribution

---

### Phase 3: $ZENIX Token (Months 12-24)

**Tradeable cryptocurrency with proper compliance**

- **$ZENIX** token on public blockchain (ERC-20 or Solana SPL)
- **Tradeable** on exchanges (unlike Zenix Credits)
- Backed by proof of contribution history from Phase 1-2
- Initial distribution:
  - Airdrop to loyalty participants (based on historical contribution)
  - Public sale/auction (with legal compliance)
  - Team/treasury allocation
- Token utility:
  - Pay for premium skills on marketplace
  - Governance rights (DAO voting)
  - Staking for network relay nodes
  - Can be redeemed for Zenix Credits (one-way bridge)

**Relationship to Zenix Credits:**
- $ZENIX → Zenix Credits: Allowed (redemption)
- Zenix Credits → $ZENIX: Not allowed (prevents money laundering)
- Both accepted for payment on Zenix Hub

**Legal Requirements:**
- Securities counsel review
- Potential SEC registration or exemption (Reg D, Reg A+)
- KYC/AML compliance for public sale
- Clear distinction from prepaid credit system
- Token utility focus (not investment contract)

**Technical Stack:**
- Smart contracts (Solidity for EVM or Rust for Solana)
- Redemption bridge in Zenix Hub
- Blockchain integration with libp2p gossip layer
- DEX listings (Uniswap, Raydium, etc.)

**Purpose:**
- Enable market-driven pricing
- Create tradeable asset for contributors
- Establish sustainable tokenomics
- Attract crypto-native users and investors

---

## Risk Mitigation

### Credit Card Model for Disputes

- Per-transaction tolerance: ±5%
- Monthly tolerance: ±10%
- Chargeback-style dispute resolution
- Refund pool funded by network fees

### Progression Gates

- Phase 2 only begins if Phase 1 shows sustained usage (100+ active users)
- Phase 3 only begins if legal review is favorable and loyalty system is stable
- Each phase can be extended or cancelled based on learnings

---

## Timeline Summary

| Phase | Duration | Key Milestone | Deliverable |
|-------|----------|---------------|-------------|
| **Zenix Credits** | Months 1-6 | 1000 credits transacted | Zenix Hub web portal |
| **Loyalty Rewards** | Months 6-12 | 100 monthly active contributors | Automated bonus system |
| **$ZENIX Token** | Months 12-24 | Token launch with legal compliance | Smart contract + DEX listing |

---

## Usage Modes

### Private Mesh (No Payment Required)
- Use **Zenix Service** + **Zenix Network** only
- No account, no payment, no Zenix Hub
- Peer authentication via libp2p or Tailscale
- Example: Personal devices, family/team networks

### Public Marketplace (Payment via Zenix Hub)
- Create account on **Zenix Hub**
- Purchase **Zenix Credits** or **Zenix Gift Cards**
- Discover and consume skills from public providers
- Optional: Earn credits by providing skills
- Future: Trade **$ZENIX** tokens

**Key Point:** Payment system is additive, not required for core functionality.

