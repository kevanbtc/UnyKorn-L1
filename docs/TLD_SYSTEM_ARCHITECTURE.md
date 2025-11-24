# Unykorn TLD System Architecture

## Executive Summary

The Unykorn TLD System transforms industry verticals into **sovereign on-chain domains** where each TLD (`.ai`, `.oil`, `.sports`, etc.) represents exclusive rights to an entire industry lane on Unykorn L1. This creates a three-tiered franchise economy:

1. **TLD Masters** (Soulbound NFTs) - Industry lane ownership
2. **Franchise Slots** - Regional business licenses under TLDs
3. **SubPasses** - Membership/subscription access for end users

## System Components

### 1. TLDRegistry.sol

**Purpose:** Central registry and source of truth for all TLD verticals.

**Key Features:**
- Stores metadata for 150+ TLDs
- Maps labels → TLD IDs (`.ai` → ID 1, `.oil` → ID 2, etc.)
- Tracks franchise issuance limits and counts
- Configures default xContract revenue splits per TLD
- Enforces scarcity (max franchises per TLD)

**Core Data Structure:**
```solidity
struct TLDInfo {
    string label;                  // "ai", "oil", "sports"
    string category;               // "tech", "energy", "sports"
    address masterOwner;           // ERC-6551 vault for master franchise
    address tldMasterNft;          // soulbound NFT contract
    address franchiseNft;          // franchise slot NFT contract
    address xContractTemplate;     // default revenue split template
    uint256 maxFranchises;         // scarcity limit per TLD
    uint256 franchisesIssued;      // current count
    bool active;                   // can create new franchises
    bool premium;                  // high-value vertical
    uint256 createdAt;
}
```

**Default Revenue Splits (Configurable per TLD):**
- Protocol: 10% (1000 bps)
- TLD Master: 5% (500 bps)
- Validator Seat: 5% (500 bps)
- Franchise Operator: 80% (8000 bps)

### 2. TLDMasterNFT.sol (Soulbound)

**Purpose:** Each token represents exclusive rights to one TLD vertical.

**Key Features:**
- **Soulbound:** Transfers disabled except via governance (slashing/repossession)
- ERC-721 with max supply = number of TLDs
- Token ID maps 1:1 to TLD in registry
- Each NFT connects to an ERC-6551 vault that:
  - Receives protocol fees & route shares
  - Holds TLD configuration rights
  - Owns franchise issuance authority

**Soulbound Enforcement:**
```solidity
function _beforeTokenTransfer(from, to, tokenId, batchSize) {
    // Allow mint and burn
    if (from == address(0) || to == address(0)) return;
    
    // Only governance can transfer (repossession)
    require(hasRole(GOVERNANCE_ROLE, msg.sender), "SOULBOUND");
}
```

**Dynamic Metadata:**
- Franchises issued count
- Total volume (aggregate from franchises)
- Yield generated
- Updated via oracle/reporter

### 3. FranchiseSlotNFT.sol

**Purpose:** Business licenses under each TLD (Layer 2).

**Key Features:**
- ERC-721 with compliance-gated transfers
- Each token = one franchise territory (e.g., "Georgia Real Estate" under `.real`)
- Transfers require:
  - KYC verification (ComplianceRegistry)
  - Jurisdiction checks (optional)
  - Not frozen
- Can be frozen by protocol (terms violation)

**Core Data:**
```solidity
struct FranchiseMetadata {
    uint256 tldId;              // Parent TLD
    string region;              // "Southeast US", "Houston Metro"
    string industry;            // Additional specificity
    address operator;           // Current operator wallet
    uint256 franchisePrice;     // Initial price (UnyUSD)
    uint256 projectedYield;     // Annual projected yield
    uint256 actualYield;        // Realized yield (updated)
    address xContractAddress;   // Revenue split contract instance
    bool frozen;                // Emergency freeze
    uint256 mintedAt;
}
```

**Example Franchises:**
- "Atlanta NIL Agency" - `.nil` + Southeast US - $250K franchise price
- "Houston Energy Hub" - `.oil` + Texas Gulf Coast - $500K franchise price
- "Georgia Real Estate Fractional" - `.real` + Southeast US - $350K franchise price

### 4. SubPassNFT.sol (ERC-1155)

**Purpose:** Subscription/membership passes under franchises.

**Key Features:**
- ERC-1155 for multiple pass types
- Tier system: Fan, Brand, Talent, Operator
- Expiration timestamps (subscription model)
- KYC gates for premium tiers
- Revocable (compliance violations)

**Pass Tiers:**
- **Fan Pass:** Low barrier, large supply (1,000-10,000+)
- **Brand Pass:** Medium tier, campaign access, capped supply
- **Talent Pass:** KYC-verified only, limited, soulbound while active
- **Operator Pass:** Internal operators, restricted

**Pass Lifecycle:**
1. Mint → set expiration (duration)
2. Active → holder can access franchise benefits
3. Expired → burns or can be renewed
4. Revoked → compliance action, burns immediately

## Integration with Existing RWA Stack

### SystemConfig Integration

TLD system registers as first-class module:

```solidity
// SystemConfig additions
address public tldRegistry;
address public tldMasterNft;
address public franchiseSlotNft;
address public subPassNft;
```

### ComplianceRegistry Integration

All transfers gated through compliance:

1. **TLDMasterNFT:** Only governance transfers (already soulbound)
2. **FranchiseSlotNFT:** 
   - `isKYCVerified(recipient)` required
   - Optional: `checkJurisdiction(recipient, region)`
3. **SubPassNFT:**
   - KYC required for Talent/Operator tiers
   - No KYC for Fan passes

### VaultProofNFT + CollateralManager

Each franchise can have:
- **VaultProof NFT** anchoring real assets (properties, oil contracts, invoices)
- **Collateral tracked** in CollateralManager:
  - TVL per TLD
  - TVL per franchise
  - Enables "Total Volume: $X" metrics

### xContracts (Revenue Splits)

Each franchise automatically instantiates:

**FranchiseAgreement:**
```solidity
struct RevenueDistribution {
    address protocol;       // 10% → UnyUSD Treasury
    address tldMaster;      // 5% → TLD vault (ERC-6551)
    address validator;      // 5% → Validator rewards pool
    address operator;       // 80% → Franchise operator
}
```

**Example Flow:**
1. Campaign revenue hits `CampaignVault`
2. Vault checks `franchiseId` → finds `tldId`
3. Loads default xContract template from TLDRegistry
4. Executes splits:
   - Protocol treasury gets 10%
   - TLD Master vault gets 5%
   - Validator pool gets 5%
   - Operator wallet gets 80%

## Deployment Sequence

### Phase 1: Deploy Contracts (Mainnet)

```bash
npx hardhat run scripts/deploy/tld/01_deploy_tld_system.js --network unykorn
```

**Deploys:**
- TLDRegistry
- TLDMasterNFT (soulbound)
- FranchiseSlotNFT (compliance-gated)
- SubPassNFT (ERC-1155)

### Phase 2: Seed 150+ TLDs

```bash
npx hardhat run scripts/deploy/tld/02_seed_tlds.js --network unykorn
```

**Creates:**
- All TLDs from `config/tlds.json`
- Mints corresponding TLDMasterNFTs to protocol treasury
- Sets default xContract splits

**Sample TLDs:**
- `.ai` (tech) - 50 max franchises - Premium
- `.oil` (energy) - 25 max franchises - Premium, SOLD
- `.sports` (sports) - 100 max franchises - Premium
- `.nil` (sports) - 75 max franchises - Premium
- `.real` (real-estate) - 150 max franchises - Premium, SOLD
- ... (150+ total)

### Phase 3: Seed Marquee Franchises

```bash
npx hardhat run scripts/deploy/tld/03_seed_franchises.js --network unykorn
```

**Creates:**
- 20 flagship franchises from `config/franchises.json`
- Examples:
  - Atlanta NIL Agency (`.nil`)
  - Houston Energy Hub (`.oil`)
  - Georgia Real Estate (`.real`)
  - Silicon Valley AI Infrastructure (`.ai`)

### Phase 4: Deploy TLD Explorer Dashboard

Launch new AWS instance (t3.large) with:
- Next.js dashboard showing TLD/franchise stats
- API endpoints: `/api/tlds`, `/api/franchises`
- Connected to Unykorn RPC

## Scarcity & Value Mechanics

### Hierarchy of Rarity

**Level 1: TLD Masters (Most Scarce)**
- Fixed supply: ~150 TLDs
- Soulbound (non-transferable)
- Each one unique industry vertical
- Some marked SOLD (`.oil`, `.real`, `.finance`)
- Others AVAILABLE or RESERVED

**Level 2: Franchise Slots (Scarce per TLD)**
- Limited per TLD + region
- `.ai` / "Bay Area" → max 5 slots
- `.real` / "Southeast US" → max 10 slots
- Different pricing tiers:
  - High ticket: finance ($500K+), energy ($400K+)
  - Medium: sports ($300K), real estate ($350K)
  - Lower barrier: entertainment ($250K), NIL ($250K)

**Level 3: SubPasses (Controlled Supply)**
- Multiple tiers within each franchise
- Fan Pass: 10,000 supply - cheap
- Brand Pass: 1,000 supply - capped
- Talent Pass: 100 supply - KYC only

### On-Chain Rarity Signals

TLDRegistry stores scarcity parameters:
```solidity
function getFranchiseStats(uint256 tldId) returns (
    uint256 issued,    // 23 franchises minted
    uint256 max,       // 50 max allowed
    uint256 available, // 27 remaining
    bool canIssue     // true if active && available > 0
)
```

Display in Blockscout dashboard:
- "Franchise Slots: 23 / 50" (visual progress bar)
- "Pass Tier: 1,000 / 10,000" (supply tracker)
- "TLD Status: SOLD" or "AVAILABLE"

## Explorer Dashboard Mockup

### `/tlds` Page

```
╔════════════════════════════════════════════════════════════════╗
║                      UNYKORN TLD NETWORKS                      ║
╠════════════════════════════════════════════════════════════════╣
║                                                                ║
║  Total TLDs: 150        Active: 147        Premium: 45        ║
║  Total Volume: $2.4B    Franchises: 432    Passes: 12.8K     ║
║                                                                ║
╠════════════════════════════════════════════════════════════════╣
║  TLD          Category      Status       Franchises   Volume  ║
╠════════════════════════════════════════════════════════════════╣
║  .ai          Tech          AVAILABLE    12 / 50      $240M   ║
║  .oil         Energy        SOLD         25 / 25      $850M   ║
║  .sports      Sports        AVAILABLE    43 / 100     $320M   ║
║  .nil         Sports        AVAILABLE    18 / 75      $180M   ║
║  .real        Real Estate   SOLD         87 / 150     $420M   ║
║  .finance     Finance       SOLD         30 / 30      $950M   ║
║  ...                                                           ║
╚════════════════════════════════════════════════════════════════╝
```

### `/tlds/ai` Detail Page

```
╔════════════════════════════════════════════════════════════════╗
║                    .ai - ARTIFICIAL INTELLIGENCE               ║
╠════════════════════════════════════════════════════════════════╣
║  Master Owner:  0x1234...5678 (DigitalGiant Vault)            ║
║  Status:        AVAILABLE                                      ║
║  Max Franchises: 50                                            ║
║  Issued:        12 (24%)  [████░░░░░░░░░░░░░░░░░░░]           ║
║  Total Volume:  $240M USD                                      ║
║  Yield (Annual): $85M USD                                      ║
╠════════════════════════════════════════════════════════════════╣
║                     ACTIVE FRANCHISES                          ║
╠════════════════════════════════════════════════════════════════╣
║  Silicon Valley AI Infrastructure                             ║
║    Region: San Francisco Bay Area                             ║
║    Price: $750K  |  Yield: $250K/yr  |  [View Details →]     ║
║                                                                ║
║  Austin AI Research Hub                                        ║
║    Region: Texas                                               ║
║    Price: $500K  |  Yield: $180K/yr  |  [View Details →]     ║
║                                                                ║
║  ... (10 more franchises)                                     ║
╠════════════════════════════════════════════════════════════════╣
║  [ Acquire Franchise Slot ] [ View Master NFT ]               ║
╚════════════════════════════════════════════════════════════════╝
```

## API Endpoints

### `GET /api/tlds`

Returns all TLDs with stats:
```json
{
  "total": 150,
  "active": 147,
  "tlds": [
    {
      "tldId": 1,
      "label": "ai",
      "category": "tech",
      "status": "available",
      "premium": true,
      "maxFranchises": 50,
      "franchisesIssued": 12,
      "totalVolume": "240000000",
      "masterOwner": "0x1234...",
      "explorerUrl": "https://scan.unykorn.org/tld/ai"
    },
    // ... more TLDs
  ]
}
```

### `GET /api/tlds/:label`

Returns single TLD detail:
```json
{
  "tldId": 1,
  "label": "ai",
  "category": "tech",
  "status": "available",
  "premium": true,
  "maxFranchises": 50,
  "franchisesIssued": 12,
  "availableFranchises": 38,
  "totalVolume": "240000000",
  "yieldGenerated": "85000000",
  "masterOwner": "0x1234...",
  "masterNftId": 1,
  "franchises": [
    {
      "franchiseId": 45,
      "name": "Silicon Valley AI Infrastructure",
      "region": "San Francisco Bay Area",
      "franchisePrice": "750000",
      "projectedYield": "250000",
      "actualYield": "280000",
      "operator": "0x5678...",
      "explorerUrl": "https://scan.unykorn.org/franchise/45"
    },
    // ... more franchises
  ]
}
```

### `GET /api/franchises`

Returns all franchises across all TLDs:
```json
{
  "total": 432,
  "franchises": [
    {
      "franchiseId": 45,
      "tld": "ai",
      "name": "Silicon Valley AI Infrastructure",
      "region": "San Francisco Bay Area",
      "franchisePrice": "750000",
      "projectedYield": "250000",
      "actualYield": "280000",
      "operator": "0x5678...",
      "status": "active",
      "explorerUrl": "https://scan.unykorn.org/franchise/45"
    },
    // ... more franchises
  ]
}
```

## Security Considerations

### Soulbound Enforcement

TLDMasterNFT is soulbound to prevent:
- Speculative trading of industry verticals
- Loss of protocol control over TLD governance
- Centralization by whales buying multiple TLDs

**Exception:** Governance can transfer for:
- Slashing (terms violation)
- Repossession (non-performance)
- Emergency protocol actions

### Compliance Gates

FranchiseSlotNFT transfers require:
- KYC verification (ComplianceRegistry)
- Jurisdiction matching (optional, per-TLD)
- Not frozen status

SubPassNFT:
- Premium tiers (Talent, Operator) require KYC
- Expiration enforcement prevents stale passes
- Revocation mechanism for violations

### Protocol Admin Controls

Only protocol admin can:
- Create new TLDs
- Update TLD configuration
- Freeze/unfreeze franchises
- Revoke passes

## Next Steps

### 1. Deploy to Mainnet
```bash
# Deploy contracts
npx hardhat run scripts/deploy/tld/01_deploy_tld_system.js --network unykorn

# Seed TLDs
npx hardhat run scripts/deploy/tld/02_seed_tlds.js --network unykorn

# Seed franchises
npx hardhat run scripts/deploy/tld/03_seed_franchises.js --network unykorn
```

### 2. Launch AWS Instance

Spin up t3.large for TLD API/dashboard:
```bash
# Launch instance
aws ec2 run-instances \
  --image-id ami-0c55b159cbfafe1f0 \
  --instance-type t3.large \
  --key-name unykorn-tld-key \
  --security-group-ids sg-xxx \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=unykorn-tld-api}]'
```

### 3. Deploy Dashboard

Next.js app showing:
- TLD browser (/tlds)
- Franchise explorer (/franchises)
- Real-time stats (volume, yield, supply)
- Scarcity indicators

### 4. Integrate with Blockscout

Add custom pages:
- TLD Networks tab
- RWA Dashboard (VaultProofNFT, UnyUSD stats)
- Franchise leaderboard

### 5. Brand Explorer

Update `scan.unykorn.org`:
- Unykorn logo + custom colors
- Top nav: Docs, RWA Protocol, Developers, TLDs
- Footer links to TLD dashboard

## Marketing Materials → On-Chain Reality

**Before (Marketing Copy):**
> "Own an Industry Lane - 150 TLD verticals available"

**After (Live On-Chain):**
> "Browse 150 TLDs on Unykorn L1 - View on scan.unykorn.org/tlds"

**Before:**
> "Atlanta NIL Agency - $250K franchise, $85K projected yield"

**After:**
> "View live: scan.unykorn.org/franchise/45 - Current yield: $87K"

**Before:**
> "Silicon Valley AI - GPU cluster tokenization"

**After:**
> "Smart contract: 0x1234... - TVL: $12.5M - View vault proof"

## Summary

The TLD system transforms FranchiseOS from marketing copy into a **live, sovereign franchise economy** on Unykorn L1:

✅ **150+ TLDs** as soulbound master franchises
✅ **Franchise slots** with real pricing, yields, territories
✅ **SubPasses** for end-user access and subscriptions
✅ **Revenue splits** via xContracts (protocol, TLD, validator, operator)
✅ **Compliance-gated** transfers (KYC, jurisdiction checks)
✅ **Scarcity enforced** on-chain (max franchises, pass supplies)
✅ **Explorer integration** (custom Blockscout pages)
✅ **API endpoints** for external integrations

This is no longer "insanely well-organized mad scientist lab" — this is a **production-ready sovereign TLD layer** that turns every industry vertical into an on-chain asset with real economic flows.
