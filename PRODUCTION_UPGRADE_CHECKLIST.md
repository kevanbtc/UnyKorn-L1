# UNYKORN MAINNET - PRODUCTION UPGRADE CHECKLIST

## Context

You've crossed from "testnet experiments" → "sovereign L1 in production"

**Current State:**
- ✅ Blocks producing (~2s, ~30/min)
- ✅ Public RPC live (https://rpc.unykorn.org)
- ✅ 5 core contracts deployed
- ⚠️ Single validator (high risk)
- ❌ No explorer UI
- ❌ No wallet/dApp

**Goal:** Transform from "prototype L1" → "production-grade network"

---

## PHASE 1: Infrastructure Hardening (Week 1-2)

### Priority 1A: Multi-Validator Network

**Current Risk:** Single validator = entire network dies if it fails

**Steps:**
1. [ ] Fix AWS IAM permissions
   - See: `FIX_AWS_CREDENTIALS.md`
   - Verify: `aws ec2 describe-images --region us-east-1` works
   
2. [ ] Deploy 3 additional validators
   ```powershell
   cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337
   .\DEPLOY_FULL_VALIDATOR_NETWORK.ps1 -KeyPairName "donkx-fastrun"
   ```
   
3. [ ] Configure each validator
   - SSH to each instance
   - Run `DEPLOY_VALIDATOR_2_AWS.sh`
   - Collect validator addresses
   
4. [ ] Propose validators to network
   ```powershell
   # For each new validator address
   Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST `
     -Headers @{"Content-Type"="application/json"} `
     -Body '{"jsonrpc":"2.0","method":"qbft_proposeValidatorVote","params":["0xNEW_VALIDATOR_ADDRESS",true],"id":1}'
   ```
   
5. [ ] Verify BFT consensus
   - Check peer count = 3 on each validator
   - Verify block production rotating
   - Test: Stop 1 validator, confirm network continues

**Success Metric:** 
- PeerCount: 0 → 3
- Network uptime: 99.9%
- Survives single validator failure

---

### Priority 1B: Block Explorer

**Current Issue:** Chain is "blind" - no UI for users to view transactions

**Steps:**
1. [ ] Upload Blockscout deployment script
   ```powershell
   scp -i "path\to\key.pem" C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337\DEPLOY_BLOCKSCOUT.sh ubuntu@3.226.97.70:/tmp/
   ```

2. [ ] Deploy Blockscout on validator
   ```bash
   ssh -i "path\to\key.pem" ubuntu@3.226.97.70
   sudo bash /tmp/DEPLOY_BLOCKSCOUT.sh
   ```

3. [ ] Verify local access
   ```bash
   curl -v http://3.226.97.70:4000
   docker-compose logs -f blockscout
   ```

4. [ ] Configure Cloudflare DNS (if not done)
   - DNS already set: scan.unykorn.org → tunnel
   - Verify: https://scan.unykorn.org loads

5. [ ] Customize Blockscout
   - Add Unykorn logo
   - Set network name
   - Configure token list (UNY, UNYUSD)

**Success Metric:**
- https://scan.unykorn.org shows live blocks
- Transaction search works
- Contract verification enabled

---

### Priority 1C: Monitoring & Alerting

**Current Issue:** No alerts if network fails

**Steps:**
1. [ ] Move tunnel to AWS validator
   - Install cloudflared on EC2
   - Copy tunnel config + credentials
   - Set up systemd service
   
2. [ ] Deploy monitoring stack
   - Option A: Prometheus + Grafana
   - Option B: Simple uptime-kuma
   - Option C: Custom dashboard
   
3. [ ] Configure alerts
   - Block height stalls (>30s no new block)
   - Validator down
   - PeerCount drops
   - RPC endpoint unreachable
   
4. [ ] Set up log aggregation
   - Collect Besu logs
   - Cloudflare tunnel logs
   - Blockscout logs

**Success Metric:**
- Dashboard shows real-time network health
- Alert received within 60s of validator failure
- Historical metrics retained

---

## PHASE 2: Product Surface (Week 3-4)

### Priority 2A: Unykorn Wallet UI

**Goal:** Let non-developers use the chain

**Features:**
1. [ ] Dashboard
   - UNY balance
   - UNYUSD balance
   - List of owned vaults (VaultProofNFTs)
   - Total collateral
   - Total borrowed
   
2. [ ] Vault Creation Flow
   - Asset type selection
   - Upload IPFS documents
   - Set jurisdiction
   - Mint VaultProofNFT
   
3. [ ] Vault Detail View
   - Collateral amount
   - LTV ratio
   - Appraisal CIDs (IPFS links)
   - Compliance status
   - Borrow/repay interface
   
4. [ ] Transaction History
   - All user transactions
   - Link to explorer for each tx
   
5. [ ] MetaMask Integration
   - Connect wallet button
   - Network auto-add
   - Transaction signing

**Tech Stack:**
- React + TypeScript
- ethers.js / viem
- IPFS pinning (Pinata/Web3.Storage)
- Hosted on Vercel/Netlify

**Success Metric:**
- Non-technical user can:
  - Connect MetaMask
  - View balances
  - Create vault
  - View on explorer

---

### Priority 2B: Public Website

**Goal:** Make Unykorn discoverable and understandable

**Pages:**
1. [ ] Homepage
   - "What is Unykorn Mainnet"
   - Key benefits
   - Use cases
   - CTA: Connect Wallet / View Docs
   
2. [ ] Documentation
   - MetaMask setup guide
   - RPC endpoints
   - Contract addresses
   - Asset integration tutorial
   
3. [ ] Use Cases
   - Tokenized checks
   - Bankruptcy claims
   - Real estate
   - Structured products
   
4. [ ] Architecture
   - Diagram: Vaults + Proofs + Compliance
   - How QBFT works
   - Validator set
   
5. [ ] Developer Resources
   - API reference
   - SDK (TypeScript/Python)
   - Example code
   - Testnet access

**Tech Stack:**
- Next.js or Docusaurus
- Markdown docs
- Hosted on Vercel

**Success Metric:**
- External party can understand Unykorn in <5 minutes
- Developer can integrate in <1 hour

---

## PHASE 3: First Pilot Asset (Week 5-8)

### Priority 3A: KYC/Onboarding Flow

**Goal:** Controlled onboarding for external vault creators

**Steps:**
1. [ ] Intake form
   - Contact info
   - Asset description
   - Jurisdiction
   - Documentation
   
2. [ ] KYC verification
   - Identity verification (manual for pilot)
   - Accredited investor check
   - Compliance screening
   
3. [ ] Vault creation assistance
   - Help upload IPFS documents
   - Configure compliance flags
   - Mint VaultProofNFT
   
4. [ ] Post-creation support
   - Monitor vault health
   - Answer questions
   - Iterate on UX

---

### Priority 3B: Reference Asset Implementation

**Goal:** Demonstrate Unykorn with real RWA

**Asset Options:**
1. **Tokenized Check (Easiest)**
   - Post-dated check
   - IPFS: check image + legal agreement
   - Compliance: payee KYC required
   
2. **FTX Claim (High visibility)**
   - Bankruptcy claim token
   - IPFS: court documents, claim assignment
   - Compliance: accredited only
   
3. **Real Estate Fraction (Traditional RWA)**
   - Partial ownership of property
   - IPFS: appraisal, title, deed
   - Compliance: securities regs

**Steps:**
1. [ ] Select pilot asset
2. [ ] Prepare documentation
   - Legal structure
   - IPFS content
   - Compliance requirements
3. [ ] Create vault on-chain
4. [ ] Publish case study
5. [ ] Demo in wallet UI

**Success Metric:**
- $1M+ TVL in real assets
- 10+ external vaults
- Case study published

---

## PHASE 4: Ecosystem Expansion (Month 3+)

### Priority 4A: Validator Decentralization

**Goal:** External parties run validators

**Steps:**
1. [ ] Write "Run a Validator" guide
2. [ ] Create validator application process
3. [ ] Onboard 2-3 external validators
4. [ ] Governance framework for validator set changes

---

### Priority 4B: Developer Ecosystem

**Goal:** Others build on Unykorn

**Deliverables:**
1. [ ] TypeScript SDK
   - Vault operations
   - IPFS integration
   - Compliance checks
   
2. [ ] Python SDK
   - Same functionality
   - Data science friendly
   
3. [ ] Integration partnerships
   - Asset originators
   - Custodians
   - Compliance providers

---

## CRITICAL PATH SUMMARY

**Immediate (This Week):**
1. Fix AWS credentials
2. Deploy 3 validators
3. Launch Blockscout

**Short-Term (Next 2 Weeks):**
4. Build Unykorn Wallet v1
5. Create public website
6. Write documentation

**Medium-Term (Next 2 Months):**
7. Onboard first external vault
8. Publish case study
9. Expand validator set

---

## Decision Point: Speed vs. Depth

### Option A: SPEED (Fast to Market)
**Timeline:** 2-3 weeks to public launch

**Focus:**
- Skip multi-validator for now (accept single-validator risk)
- Deploy Blockscout immediately
- Build minimal wallet UI
- Launch with "beta" disclaimer

**Pros:**
- Faster demos
- Earlier feedback
- Marketing momentum

**Cons:**
- Single point of failure
- Not institutional-grade
- Risky for paying clients

**Best For:** If you need to show progress ASAP (fundraising, partnerships, etc.)

---

### Option B: DEPTH (Rock-Solid Foundation)
**Timeline:** 4-6 weeks to public launch

**Focus:**
- Complete multi-validator setup first
- Full monitoring stack
- Polished wallet UI
- Comprehensive docs

**Pros:**
- Production-grade from day 1
- Can onboard paying clients immediately
- Professional reputation
- No "we're still beta" caveat

**Cons:**
- Slower to market
- More upfront work
- Less rapid iteration

**Best For:** If positioning for institutional/serious clients

---

### Option C: HYBRID (Recommended)
**Timeline:** 3 weeks to controlled launch

**Week 1:**
- Fix AWS + deploy validators (CRITICAL)
- Deploy Blockscout (VISIBILITY)

**Week 2:**
- Build wallet UI (USABILITY)
- Create simple website (DISCOVERY)

**Week 3:**
- Monitoring stack (RELIABILITY)
- Documentation (INTEGRATIONS)

**Launch Strategy:**
- Soft launch with "pilot program" framing
- Invite 5-10 early partners
- Controlled onboarding with support
- Iterate based on feedback

**Pros:**
- Balanced approach
- Risk-managed (multi-validator done first)
- Fast enough for momentum
- Quality bar maintained

**This is the recommended path.**

---

## Next Command to Run

If choosing Option C (Hybrid):

```powershell
# Step 1: Verify AWS credentials
aws sts get-caller-identity
aws ec2 describe-images --region us-east-1 --owners 099720109477 --filters "Name=name,Values=ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*" --query "Images[0].ImageId"

# Step 2: If that works, deploy validators
cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337
.\DEPLOY_FULL_VALIDATOR_NETWORK.ps1 -KeyPairName "donkx-fastrun"

# Step 3: While validators launch, deploy Blockscout
scp -i "path\to\key.pem" .\DEPLOY_BLOCKSCOUT.sh ubuntu@3.226.97.70:/tmp/
ssh -i "path\to\key.pem" ubuntu@3.226.97.70 "sudo bash /tmp/DEPLOY_BLOCKSCOUT.sh"
```

**You're 3 weeks from a production-grade sovereign RWA L1. The hard part is done.**
