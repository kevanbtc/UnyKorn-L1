# TLD System Deployment Guide

Complete step-by-step guide to deploying the Unykorn TLD franchise system to mainnet.

## Prerequisites

- [ ] Unykorn mainnet RPC accessible (`https://rpc.unykorn.org`)
- [ ] Deployer wallet funded with ETH for gas
- [ ] Core RWA contracts deployed (SystemConfig, ComplianceRegistry, UnyUSDStablecoin)
- [ ] Hardhat environment configured (`hardhat.config.js`)
- [ ] Node.js and dependencies installed (`npm install`)

## Deployment Sequence

### Phase 1: Deploy Core TLD Contracts (15-20 minutes)

```bash
# Deploy TLDRegistry, TLDMasterNFT, FranchiseSlotNFT, SubPassNFT
npx hardhat run scripts/deploy/tld/01_deploy_tld_system.js --network unykorn

# Expected output:
# ✅ TLDRegistry deployed to: 0x...
# ✅ TLDMasterNFT deployed to: 0x...
# ✅ FranchiseSlotNFT deployed to: 0x...
# ✅ SubPassNFT deployed to: 0x...
```

**What this does:**
- Deploys all 4 core TLD contracts
- Grants MINTER_ROLE permissions
- Saves deployment artifacts to `deployments/tld/TLD_DEPLOYMENT_SUMMARY.json`
- Provides explorer links for verification

**Verify on explorer:**
```
https://scan.unykorn.org/address/[TLDRegistry address]
https://scan.unykorn.org/address/[TLDMasterNFT address]
```

---

### Phase 2: Seed 150+ TLDs (10-15 minutes)

```bash
# Seed all TLDs from config/tlds.json
npx hardhat run scripts/deploy/tld/02_seed_tlds.js --network unykorn

# Expected output:
# ✅ 155 TLDs seeded successfully
# 💾 Results saved to: deployments/tld/TLD_SEED_RESULTS.json
```

**What this does:**
- Reads `config/tlds.json` (155+ TLDs)
- Creates each TLD in TLDRegistry
- Mints corresponding soulbound TLDMasterNFT
- Sets default xContract revenue splits
- Rate limits to 100ms between TLDs (prevents RPC overload)

**Verify TLDs:**
```bash
# Check a few TLDs on explorer
https://scan.unykorn.org/token/[TLDMasterNFT address]/instance/1  # .ai
https://scan.unykorn.org/token/[TLDMasterNFT address]/instance/2  # .oil
https://scan.unykorn.org/token/[TLDMasterNFT address]/instance/3  # .sports
```

---

### Phase 3: Seed Marquee Franchises (5-10 minutes)

```bash
# Seed initial franchises from config/franchises.json
npx hardhat run scripts/deploy/tld/03_seed_franchises.js --network unykorn

# Expected output:
# ✅ Success: 20 franchises
# ⚠️  Skipped: 0
# ❌ Failed: 0
# 💾 Results saved to: deployments/tld/FRANCHISE_SEED_RESULTS.json
```

**What this does:**
- Reads `config/franchises.json` (20 marquee franchises)
- Mints FranchiseSlotNFT for each franchise
- Links to TLD via `tldId`
- Sets `franchisePrice`, `projectedYield`, `region`, `industry`
- Records franchise issuance in TLDRegistry

**Verify franchises:**
```bash
https://scan.unykorn.org/token/[FranchiseSlotNFT address]/instance/1  # Atlanta NIL
https://scan.unykorn.org/token/[FranchiseSlotNFT address]/instance/2  # Houston Energy
```

---

### Phase 4: Deploy xContract Templates (5 minutes)

```bash
# Deploy RevenueRouter and FranchiseAgreement templates
npx hardhat run scripts/deploy/tld/04_deploy_xcontracts.js --network unykorn

# Expected output:
# ✅ RevenueRouter deployed to: 0x...
# Default splits: 10% / 5% / 5% / 80%
```

**Before running, update these placeholders in `04_deploy_xcontracts.js`:**
```javascript
const UNYUSD_ADDRESS = "0x..."; // Your deployed UnyUSD stablecoin
const PROTOCOL_TREASURY = "0x..."; // Protocol treasury address
const VALIDATOR_REWARDS_POOL = "0x..."; // Validator rewards pool
```

**What this does:**
- Deploys `RevenueRouter` with default 10/5/5/80 splits
- Configures payment token (UnyUSD)
- Sets protocol treasury and validator pool addresses
- Saves deployment artifacts

---

### Phase 5: Configure Revenue Routing (Manual - 30 minutes)

For each franchise, configure its revenue route:

```javascript
// Example: Configure Atlanta NIL Agency (franchise #1)
const revenueRouter = await ethers.getContractAt("RevenueRouter", ROUTER_ADDRESS);

await revenueRouter.configureRoute(
  1, // franchiseId
  "0x...", // tldMaster address (TLD vault for .nil)
  "0x...", // operator address (franchise owner)
  {
    protocolBps: 1000,  // 10%
    tldMasterBps: 500,  // 5%
    validatorBps: 500,  // 5%
    operatorBps: 8000   // 80%
  }
);
```

**Automate this step:**
Create `scripts/deploy/tld/05_configure_routes.js` to read franchise data and configure all routes automatically.

---

### Phase 6: Update Contract References (5 minutes)

Link xContract addresses back to franchises:

```javascript
// Update each FranchiseSlotNFT to store its RevenueRouter address
const franchiseNFT = await ethers.getContractAt("FranchiseSlotNFT", FRANCHISE_NFT_ADDRESS);

// For each franchise
await franchiseNFT.setXContract(
  1, // franchiseId
  REVENUE_ROUTER_ADDRESS
);
```

---

## Post-Deployment Verification

### 1. Contract Verification on Explorer

```bash
# Verify source code on Blockscout
npx hardhat verify --network unykorn [CONTRACT_ADDRESS] [CONSTRUCTOR_ARGS]

# Example:
npx hardhat verify --network unykorn 0x123... 0xABC... 0xDEF...
```

### 2. Functional Testing

```javascript
// Test TLD lookup
const tldRegistry = await ethers.getContractAt("TLDRegistry", REGISTRY_ADDRESS);
const aiTLD = await tldRegistry.getTldByLabel("ai");
console.log("AI TLD:", aiTLD);

// Test franchise lookup
const franchiseNFT = await ethers.getContractAt("FranchiseSlotNFT", FRANCHISE_NFT_ADDRESS);
const franchise1 = await franchiseNFT.getFranchise(1);
console.log("Atlanta NIL:", franchise1);

// Test revenue routing calculation
const router = await ethers.getContractAt("RevenueRouter", ROUTER_ADDRESS);
const splits = await router.calculateSplits(1, ethers.utils.parseEther("1000"));
console.log("Splits for $1000:", splits);
```

### 3. Explorer Integration

Tag important contracts in Blockscout:

- TLDRegistry → "Unykorn TLD Registry"
- TLDMasterNFT → "Unykorn TLD Master"
- FranchiseSlotNFT → "Unykorn Franchise Slots"
- SubPassNFT → "Unykorn Sub Passes"
- RevenueRouter → "Unykorn Revenue Router"

Add custom pages:
- `/tlds` - Browse all TLDs
- `/franchises` - Browse all franchises

---

## Configuration Files Reference

### config/tlds.json
```json
[
  {
    "label": "ai",
    "category": "tech",
    "status": "available",
    "premium": true,
    "maxFranchises": 50,
    "description": "Artificial Intelligence & Machine Learning"
  }
]
```

### config/franchises.json
```json
[
  {
    "name": "Atlanta NIL Agency",
    "tld": "nil",
    "region": "Southeast US",
    "industry": "NIL + AI",
    "franchisePrice": 250000,
    "projectedYield": 85000,
    "operator": "0x..."
  }
]
```

---

## Deployment Artifacts

All deployment data saved to `deployments/tld/`:

- `TLD_DEPLOYMENT_SUMMARY.json` - Contract addresses and roles
- `TLD_SEED_RESULTS.json` - 155 TLD creation results
- `FRANCHISE_SEED_RESULTS.json` - 20 franchise creation results
- `XCONTRACT_DEPLOYMENT_SUMMARY.json` - xContract addresses and config

---

## Troubleshooting

### "TLD already exists"
- Check `TLD_SEED_RESULTS.json` for already-seeded TLDs
- Script automatically skips duplicates

### "Route not configured"
- Ensure Phase 5 (revenue routing) is complete
- Check `RevenueRouter.getRoute(franchiseId)` returns active route

### "Insufficient gas"
- Increase gas limit in `hardhat.config.js`
- Check deployer wallet has sufficient ETH

### "KYC verification failed"
- Ensure ComplianceRegistry is deployed and configured
- Add deployer address to KYC whitelist for testing

---

## Next Steps After Deployment

1. **Build TLD Dashboard**
   - Next.js app showing TLD/franchise data
   - API endpoints: `/api/tlds`, `/api/franchises`
   - Deploy to AWS t3.large instance

2. **Integrate into scan.unykorn.org**
   - Add "TLD Networks" tab to explorer
   - Custom franchise pages
   - RWA dashboard showing TVL per TLD

3. **Enable Franchise Acquisition**
   - Build mint/purchase flows
   - Accept UnyUSD payments
   - Automatic revenue routing

4. **Launch Marketing**
   - Announce TLD system on socials
   - Publish docs: `https://docs.unykorn.org/tld-system`
   - Open franchise applications

---

## Contact & Support

- **Documentation:** `docs/TLD_SYSTEM_ARCHITECTURE.md`
- **Configuration:** `config/tlds.json`, `config/franchises.json`
- **Deployment Scripts:** `scripts/deploy/tld/`
- **Explorer:** `https://scan.unykorn.org`

**Status Dashboard:** Check `INFRASTRUCTURE_STATUS.md` for live system health.
