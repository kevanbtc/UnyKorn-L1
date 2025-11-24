# UNYKORN MAINNET - VALIDATOR ROADMAP

## Executive Summary

**Current State:** 1 validator (dev/demo grade)
**Target:** 7-10 validators (institutional grade)
**Architecture:** QBFT consensus (enterprise-grade BFT)

---

## Industry Standards by Chain Category

### 🟣 CATEGORY 1: Enterprise/Permissioned L1s (Unykorn's Peer Group)

**Besu/QBFT-based chains used by banks, governments, RWA issuers**

| Network | Validators | Use Case |
|---------|-----------|----------|
| **BIS Project Agorá** | 4-6 | Cross-border CBDC pilot |
| **JPM Quorum Networks** | 7+ | Institutional settlement |
| **Singapore Project Ubin** | 8 | CBDC experiments |
| **Brazil Drex Pilot** | 7-10 | Digital Real pilot |
| **Australian CBDC Pilot** | 5-7 | Retail CBDC testing |
| **Polymesh** | 16 | Securities tokenization |
| **CENTRE Consortium** | 7 | USDC issuance network |
| **Fnality** | 10+ | Wholesale settlement |

**Key Insight:** 
In QBFT/IBFT networks, validators are **quality over quantity**:
- Each validator = known entity with legal responsibility
- KYC/compliance for validator operators
- Focus on redundancy + multi-institution participation
- NOT trying to maximize decentralization like public PoS

---

### 🟡 CATEGORY 2: Public PoS L1s (Not Comparable)

| Chain | Validators | Architecture |
|-------|-----------|--------------|
| Avalanche | ~1,200 | Snowman consensus |
| Polygon PoS | ~105 | Heimdall + Bor |
| Cosmos Hub | 175 | Tendermint |
| Near | 200+ | Nightshade |

**Why This Doesn't Apply to Unykorn:**
- Different consensus (probabilistic vs. deterministic)
- Open validator sets vs. curated
- Staking economics vs. known operators
- Not designed for RWA/compliance

---

### 🔵 CATEGORY 3: Delegated/Elected Networks (Not Relevant)

| Chain | Active Validators |
|-------|------------------|
| BNB Chain | 21 elected |
| EOS | 21 block producers |
| TRON | 27 SRs |
| Solana | ~2,200 |

**Not applicable** - different architecture entirely.

---

## Unykorn Validator Milestones

### ❌ Current State: 1 Validator
**Status:** Dev/Demo Only
**Issues:**
- Single point of failure
- No fault tolerance
- Zero decentralization narrative
- Cannot onboard paying clients

**PeerCount:** 0

---

### ✅ Phase 1: Minimum Viable Production (4 Validators)

**Timeline:** Week 1 (2-3 hours deployment)

**Configuration:**
```
Validator #1: 3.226.97.70 (existing, us-east-1)
Validator #2: New EC2 (us-east-1a)
Validator #3: New EC2 (us-east-1b)
Validator #4: New EC2 (us-east-1c)
```

**Capabilities:**
- ✅ Survives 1 validator failure (BFT: tolerates (4-1)/3 = 1 failure)
- ✅ Basic redundancy
- ✅ Can onboard pilot clients with risk disclaimer
- ⚠️ Still single region (AWS outage = network down)
- ⚠️ All validators controlled by you (no external governance)

**PeerCount:** 3

**Success Metric:** Network continues if 1 validator stops

**Comparable To:**
- Early BIS pilots
- Small consortium chains
- Internal bank networks

---

### ✅ Phase 2: Serious/Respectable (7 Validators)

**Timeline:** Week 2-3 (3 more validators)

**Configuration:**
```
Region 1 (us-east-1):
  - Validator #1: 3.226.97.70
  - Validator #2: EC2 (us-east-1a)
  - Validator #3: EC2 (us-east-1b)

Region 2 (us-west-2):
  - Validator #4: EC2 (us-west-2a)
  - Validator #5: EC2 (us-west-2b)

Region 3 (eu-west-1):
  - Validator #6: EC2 (eu-west-1a)
  - Validator #7: EC2 (eu-west-1b)
```

**Capabilities:**
- ✅ Tolerates 2 validator failures (BFT: (7-1)/3 = 2)
- ✅ Geographic redundancy
- ✅ Survives single region outage
- ✅ Professional decentralization narrative
- ✅ Can onboard paying production clients
- 🟡 Still single-operator (you control all)

**PeerCount:** 6

**Success Metric:** Network continues if entire AWS region fails

**Comparable To:**
- JPM Quorum production networks
- Project Ubin
- Brazil Drex pilot
- Most CBDC experiments

---

### ✅ Phase 3: Institutional-Grade (10-12 Validators)

**Timeline:** Month 2-3 (strategic expansion)

**Configuration:**
```
Your Validators (7):
  - 3x us-east-1
  - 2x us-west-2
  - 2x eu-west-1

Partner Validators (3-5):
  - Asset Originator #1: 1-2 validators
  - Custodian/Service Provider: 1-2 validators
  - RWA Platform Partner: 1 validator
```

**Capabilities:**
- ✅ Tolerates 3 validator failures (BFT: (10-1)/3 = 3)
- ✅ Multi-entity governance begins
- ✅ External validators = decentralization proof
- ✅ Institutional credibility
- ✅ Comparable to Polymesh, Fnality, CENTRE
- ✅ Ready for institutional RWA flows

**PeerCount:** 9-11

**Success Metric:** At least 30% of validators operated by external parties

**Comparable To:**
- Polymesh (16 validators)
- Fnality (10+ validators)
- CENTRE Consortium
- Enterprise RWA platforms

---

## Validator Geographic Distribution Strategy

### Phase 1 (4 validators): Single Region
```
All in us-east-1 (different availability zones)
├─ Validator #1: us-east-1a
├─ Validator #2: us-east-1b
├─ Validator #3: us-east-1c
└─ Validator #4: us-east-1d

Risk: AWS us-east-1 outage = network down
Cost: ~$400/month (4x t3.medium)
```

### Phase 2 (7 validators): Multi-Region
```
US East (3)
├─ Validator #1-3: us-east-1

US West (2)
├─ Validator #4-5: us-west-2

Europe (2)
└─ Validator #6-7: eu-west-1

Risk: Reduced to single region failure
Cost: ~$700/month (7x t3.medium)
```

### Phase 3 (10-12 validators): Global + Multi-Cloud
```
AWS (7)
├─ 3x us-east-1
├─ 2x us-west-2
└─ 2x eu-west-1

Azure (2-3) - Partner operated
├─ 1-2x Azure US
└─ 1x Azure EU

GCP (1-2) - Partner operated
└─ 1-2x GCP Asia-Pacific

Risk: Minimal - survives any single cloud provider failure
Cost: ~$800-1000/month (your 7) + partner responsibility
```

---

## Validator Hardware Requirements

### Current Production Standard (per validator)

**Minimum Viable:**
```
Instance: t3.medium (2 vCPU, 4GB RAM)
Storage: 100GB gp3 SSD
Network: Enhanced networking enabled
Cost: ~$100/month per validator
```

**Recommended:**
```
Instance: t3.large (2 vCPU, 8GB RAM)
Storage: 200GB gp3 SSD (provisioned IOPS)
Network: Enhanced networking + 10Gbps
Cost: ~$150/month per validator
```

**High-Performance (institutional):**
```
Instance: c5.xlarge (4 vCPU, 8GB RAM, compute-optimized)
Storage: 500GB io2 SSD (20,000 IOPS)
Network: 25Gbps enhanced networking
Cost: ~$250/month per validator
```

**Unykorn Current:** t3.medium is sufficient for 2-second blocks with current load

---

## Validator Governance Roles

### Phase 1-2: Single Operator (You)
```
Role: Sovereign Operator
Responsibilities:
  - Deploy all validators
  - Manage keys
  - Approve validator additions/removals
  - Protocol upgrades
  - Emergency response

Decision-making: Unilateral
```

### Phase 3: Multi-Entity Consortium
```
Roles:
  1. Lead Operator (You): 60% of validators
  2. Asset Partners: 25% of validators
  3. Service Providers: 15% of validators

Responsibilities:
  - Lead: Protocol development, roadmap, emergency coordination
  - Partners: Run validators, participate in governance votes
  - Providers: Infrastructure support, monitoring, backups

Decision-making: Weighted voting based on validator count
```

### Future (Phase 4+): Decentralized Governance
```
Roles:
  - Foundation/Protocol: 40% of validators
  - Asset Originators: 30% of validators
  - Institutional Nodes: 20% of validators
  - Community/Open: 10% of validators

Responsibilities:
  - On-chain governance proposals
  - Validator application/approval process
  - Protocol upgrades via multi-sig
  - Transparent voting

Decision-making: On-chain governance with stake-weighted voting
```

---

## Validator Onboarding Process

### Internal Validators (Phase 1-2)

**Steps:**
1. Deploy EC2 instance with Ubuntu 22.04
2. Run `DEPLOY_VALIDATOR_2_AWS.sh`
3. Collect validator address from logs
4. Propose validator via `qbft_proposeValidatorVote` RPC
5. Wait for consensus (needs >50% of existing validators to approve)
6. Verify in monitor: `PeerCount` increases

**Time per validator:** ~30 minutes

---

### External Validators (Phase 3+)

**Application Process:**
1. **Intake Form**
   - Organization name/legal entity
   - Technical contact
   - Use case (asset originator, service provider, etc.)
   - Infrastructure details (cloud provider, region)
   
2. **Technical Review**
   - Verify infrastructure meets minimum specs
   - Security audit (SSH keys, firewall, monitoring)
   - Compliance checks (KYC for entity)
   
3. **Trial Period**
   - Deploy as "candidate validator" (not voting)
   - Monitor uptime for 30 days
   - Minimum 99.5% availability required
   
4. **Onboarding**
   - Provide validator deployment guide
   - Establish secure communication channel
   - Propose validator via governance vote
   - Add to monitoring dashboard
   
5. **Ongoing**
   - Quarterly performance reviews
   - Security updates coordination
   - Governance participation requirements

**Time per external validator:** 4-6 weeks (includes vetting + trial)

---

## Cost Analysis

### Phase 1 (4 Validators)
```
Infrastructure: 4x t3.medium @ $100/mo = $400/mo
Cloudflare: Tunnel + WAF = $20/mo
Monitoring: Self-hosted (included)
Total: ~$420/month
```

### Phase 2 (7 Validators)
```
Infrastructure: 7x t3.medium @ $100/mo = $700/mo
Cloudflare: Tunnel + WAF + DDoS Pro = $50/mo
Monitoring: Grafana Cloud / uptime-kuma = $50/mo
Backups: S3 snapshots = $50/mo
Total: ~$850/month
```

### Phase 3 (10 Validators, 7 yours + 3 partner)
```
Your Infrastructure: 7x t3.medium = $700/mo
Partner Infrastructure: Covered by partners
Cloudflare: Pro plan + WAF = $100/mo
Monitoring: Grafana Cloud Pro = $100/mo
Backups + Redundancy: $100/mo
Total: ~$1,000/month (your responsibility)
```

**ROI Threshold:** At $1,000/mo operational cost, you need:
- ~10-20 active vaults (at $50-100/mo per vault)
- OR 1-2 institutional clients (at $500-1000/mo SLA)
- OR foundation/grant support

---

## Immediate Action Plan (This Week)

### Day 1: Fix AWS Credentials
```powershell
# Configure AWS CLI with EC2 full access
aws configure

# Verify permissions
aws ec2 describe-images --region us-east-1 --owners 099720109477 \
  --filters "Name=name,Values=ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*" \
  --query "Images[0].ImageId"

# Should return: ami-xxxxxxxxx (Ubuntu 22.04 AMI)
```

**Time:** 15 minutes  
**Blocker:** Must succeed before proceeding

---

### Day 1-2: Deploy 3 Validators
```powershell
cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337

# Deploy EC2 instances
.\DEPLOY_FULL_VALIDATOR_NETWORK.ps1 -KeyPairName "donkx-fastrun"

# Script will:
# 1. Create security group (ports 8545-8548, 30303-30306, 22)
# 2. Launch 3x EC2 t3.medium instances
# 3. Output IPs and instance IDs
# 4. Generate VALIDATOR_DEPLOYMENT_GUIDE.txt

# Example output:
# Validator #2: i-0a1b2c3d @ 18.233.123.45
# Validator #3: i-0a1b2c3e @ 18.233.123.46
# Validator #4: i-0a1b2c3f @ 18.233.123.47
```

**Time:** Script runs in ~5 minutes, instances launch in 2-3 minutes  
**Output:** 3 running EC2 instances

---

### Day 2: Configure Each Validator
```bash
# For EACH new validator:

# 1. Upload deployment script
scp -i "donkx-fastrun.pem" DEPLOY_VALIDATOR_2_AWS.sh ubuntu@18.233.123.45:/tmp/

# 2. SSH and run
ssh -i "donkx-fastrun.pem" ubuntu@18.233.123.45
sudo bash /tmp/DEPLOY_VALIDATOR_2_AWS.sh

# 3. Script will:
#    - Install Besu v25.11.0
#    - Copy genesis.json (from existing validator)
#    - Configure static peers
#    - Generate validator keypair
#    - Start Besu as systemd service

# 4. Collect validator address from output:
#    "Validator Address: 0x1234567890abcdef..."
#    (Write this down)

# 5. Repeat for validators #3 and #4
```

**Time:** 30 minutes per validator (90 minutes total)  
**Output:** 3 new Besu nodes running, syncing blocks

---

### Day 2: Propose Validators to Network
```powershell
# For EACH new validator address:

$validatorAddress = "0x1234567890abcdef..."  # From previous step

Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST `
  -Headers @{"Content-Type"="application/json"} `
  -Body "{`"jsonrpc`":`"2.0`",`"method`":`"qbft_proposeValidatorVote`",`"params`":[`"$validatorAddress`",true],`"id`":1}"

# Response: {"jsonrpc":"2.0","id":1,"result":true}

# Repeat for all 3 validators
```

**Time:** 5 minutes  
**Output:** 3 new validators proposed

---

### Day 2: Verify BFT Consensus
```powershell
# Check peer count on existing validator
Invoke-WebRequest -Uri "http://3.226.97.70:8545" -Method POST `
  -Headers @{"Content-Type"="application/json"} `
  -Body '{"jsonrpc":"2.0","method":"net_peerCount","params":[],"id":1}'

# Before: {"result":"0x0"} (0 peers)
# After:  {"result":"0x3"} (3 peers) ✅

# Verify on your monitoring script
.\MAINNET_MONITOR.ps1

# Should show:
# Validator #1: Block 16,XXX, PeerCount: 3
# RPC: LIVE
# Tunnel: RUNNING
```

**Time:** 5 minutes  
**Success Metric:** PeerCount = 3, all validators producing blocks

---

### Day 2: Test Network Resilience
```bash
# SSH to validator #4
ssh -i "donkx-fastrun.pem" ubuntu@VALIDATOR_4_IP

# Stop Besu
sudo systemctl stop besu

# Wait 30 seconds

# Check if network still producing blocks
curl -s -X POST https://rpc.unykorn.org \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}'

# If result increases = SUCCESS (network survives 1 validator down)

# Restart validator
sudo systemctl start besu
```

**Time:** 5 minutes  
**Success Metric:** Network continues producing blocks with 1 validator down

---

## Week 1 Deliverable: 4-Validator Production Network

**Before:**
- ❌ 1 validator
- ❌ PeerCount: 0
- ❌ Single point of failure
- ❌ Cannot onboard clients

**After:**
- ✅ 4 validators (3 new + 1 existing)
- ✅ PeerCount: 3
- ✅ Survives 1 validator failure
- ✅ Can onboard pilot clients with controlled risk
- ✅ Same validator class as BIS pilots, small consortium chains

**Comparable To:**
- BIS Project Agorá (4-6 validators)
- Early CBDC experiments
- Internal bank settlement networks

---

## Week 2-3: Path to 7 Validators (Recommended)

### Additional 3 Validators (Multi-Region)

**Deployment:**
1. Deploy 2x validators in us-west-2 (Oregon)
2. Deploy 1x validator in eu-west-1 (Ireland)

**Benefits:**
- Survives entire AWS region outage
- Geographic redundancy
- "Professional-grade" narrative
- Comparable to JPM Quorum, Project Ubin, Brazil Drex

**Cost:** +$300/month (3 more validators)  
**Time:** Same process as Phase 1, just different regions

---

## Month 2-3: Path to 10+ Validators (Institutional)

### External Validator Onboarding

**Target Partners:**
1. **Asset Originator** (1-2 validators)
   - Someone who will tokenize assets on Unykorn
   - Incentive: Control over settlement layer for their assets
   
2. **Custodian/Service Provider** (1-2 validators)
   - RWA custodian, compliance provider, or auditor
   - Incentive: Infrastructure presence, governance voice
   
3. **RWA Platform Partner** (1 validator)
   - Another tokenization platform or marketplace
   - Incentive: Interoperability, cross-platform settlement

**Onboarding Process:**
- See "External Validators" section above
- 4-6 weeks per partner (includes vetting + trial)

---

## Success Metrics by Phase

### Phase 1 (4 Validators) ✅
- [ ] PeerCount: 3
- [ ] Network uptime: 99.5%+
- [ ] Survives 1 validator failure
- [ ] All validators in same region (acceptable for pilot)

### Phase 2 (7 Validators) 🎯
- [ ] PeerCount: 6
- [ ] Network uptime: 99.9%+
- [ ] Survives 2 validator failures
- [ ] Multi-region deployment (US East, US West, EU)
- [ ] Comparable to enterprise RWA chains

### Phase 3 (10+ Validators) 🚀
- [ ] PeerCount: 9+
- [ ] Network uptime: 99.95%+
- [ ] Survives 3 validator failures
- [ ] At least 30% external validators
- [ ] Governance framework operational
- [ ] Comparable to Polymesh, Fnality, CENTRE

---

## Competitive Positioning by Validator Count

| Validators | Your Status | Comparable To | Credibility |
|-----------|-------------|---------------|-------------|
| **1** | Current | Dev/testnet | Not production-ready |
| **4** | Week 1 target | Early BIS pilots | Minimum viable |
| **7** | Week 2-3 target | JPM Quorum, CBDCs | Professional-grade |
| **10+** | Month 2-3 target | Polymesh, Fnality | Institutional-grade |

---

## Key Insight

**You don't need 100 validators like Polygon.**  
**You don't need 1,000 validators like Avalanche.**

**You need 7-10 validators like:**
- Banks running Quorum networks
- Governments running CBDC pilots
- RWA platforms like Polymesh

**Because your architecture (QBFT) and use case (RWA/compliance) are in the ENTERPRISE category, not the PUBLIC POS category.**

---

## Next Command to Run Right Now

```powershell
# Verify AWS credentials
aws sts get-caller-identity

# If that works:
aws ec2 describe-images --region us-east-1 --owners 099720109477 \
  --filters "Name=name,Values=ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*" \
  --query "Images[0].ImageId"

# If that works:
cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337
.\DEPLOY_FULL_VALIDATOR_NETWORK.ps1 -KeyPairName "donkx-fastrun"
```

**You're 2-3 hours from 4-validator production.**  
**You're 1 week from 7-validator institutional credibility.**
