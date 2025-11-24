# Unykorn Blockscout Branding & Enhancement Guide

Complete guide to transforming scan.unykorn.org from generic Blockscout into a sovereign Unykorn command bridge.

## Overview

**Goal:** Make the explorer the **public witness** of:
- RWA Protocol (VaultProof, Collateral, UnyUSD)
- TLD Network (150+ industry verticals)
- Franchise slots & validator economics
- xContract revenue flows
- Compliance & Proof of Reserves

**Result:** The canonical, auditable UI for everything the chain swears is true.

---

## Phase 1: Branding & Identity (2 hours)

### Step 1: Update Environment Configuration

Copy `blockscout-config/blockscout.env.unykorn` sections into your Blockscout `.env`:

```bash
# SSH to explorer instance
ssh -i "~/donk x/donkx-fastrun.pem" ubuntu@3.226.97.70

# Navigate to Blockscout directory
cd /root/blockscout  # Or wherever your Blockscout is installed

# Backup existing config
cp .env .env.backup

# Edit configuration
vim .env
```

**Critical sections to update:**

1. **Network Identity**
```env
NEXT_PUBLIC_NETWORK_NAME=Unykorn L1
NEXT_PUBLIC_NETWORK_ID=1337
NEXT_PUBLIC_APP_NAME=Unykorn Sovereign L1 - Chain 1337
NEXT_PUBLIC_APP_HOST=scan.unykorn.org
```

2. **Branding**
```env
NEXT_PUBLIC_HOMEPAGE_BANNER_TEXT=🦄 Unykorn L1 - Sovereign RWA Network
NEXT_PUBLIC_HOMEPAGE_TAGLINE=150+ TLD Verticals • Guaranteed Revenue xContracts
```

3. **Custom Menu**
```env
NEXT_PUBLIC_MENU_ITEMS=[
  {"text":"Blocks","url":"/blocks"},
  {"text":"TLD Networks","url":"/tld"},
  {"text":"RWA Vaults","url":"/apps/rwa-dashboard"},
  {"text":"Validators","url":"/validators"},
  {"text":"Docs","url":"https://docs.unykorn.org","external":true}
]
```

### Step 2: Add Logos & Assets

Create static assets directory:

```bash
mkdir -p /root/blockscout/static
```

Upload branding assets:
- `unykorn-logo.svg` - Main logo (appears in header)
- `unykorn-icon.svg` - Favicon (32x32)
- `og-unykorn.png` - Open Graph image (1200x630)
- `uns-icon.svg` - Name service badge icon

```bash
# From local Windows machine
scp -i "~/donk x/donkx-fastrun.pem" unykorn-logo.svg ubuntu@3.226.97.70:/root/blockscout/static/
scp -i "~/donk x/donkx-fastrun.pem" og-unykorn.png ubuntu@3.226.97.70:/root/blockscout/static/
```

### Step 3: Restart Blockscout

```bash
cd /root/blockscout
docker-compose down
docker-compose up -d

# Watch logs
docker-compose logs -f frontend
```

**Verify:** Visit `https://scan.unykorn.org` - should see:
- Unykorn logo in header
- Custom menu items (TLD Networks, RWA Vaults)
- Updated tagline and network name

---

## Phase 2: Contract Verification & Tagging (1-2 hours)

### Step 1: Verify Core Contracts

Use Hardhat verification or Blockscout UI:

```bash
# From UnyKorn-L1 repo
cd c:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337

# Verify SystemConfig
npx hardhat verify --network unykorn 0x[SYSTEM_CONFIG_ADDRESS] \
  "0x[DEPLOYER]" "0x[COMPLIANCE_REGISTRY]"

# Repeat for all core contracts:
# - ComplianceRegistry
# - VaultProofNFT
# - CollateralManager
# - UnyUSDStablecoin
# - FractionalRWA
# - XRPLAnchor
```

**Or use Blockscout UI:**
1. Navigate to contract address
2. Click "Verify & Publish"
3. Select compiler version (0.8.19)
4. Enable optimization (200 runs)
5. Paste source code
6. Submit

### Step 2: Add Public Tags

Blockscout supports public tags for labeling important addresses.

**Via API:**

```bash
curl -X POST https://scan.unykorn.org/api/v1/tags \
  -H "Content-Type: application/json" \
  -d '{
    "address": "0x[CONTRACT_ADDRESS]",
    "tag": "Protocol: System Config",
    "color": "#6366f1"
  }'
```

**Via Database (if you have direct access):**

```sql
INSERT INTO address_tags (address_hash, label, color)
VALUES 
  ('0x...', 'Protocol: System Config', '#6366f1'),
  ('0x...', 'RWA: VaultProof NFT', '#8b5cf6'),
  ('0x...', 'Stablecoin: UnyUSD', '#ec4899'),
  ('0x...', 'TLD: Registry', '#f59e0b'),
  ('0x...', 'TLD: .ai Master', '#10b981');
```

**Recommended tags:**

| Contract | Tag | Color |
|----------|-----|-------|
| SystemConfig | Protocol: System Config | #6366f1 |
| ComplianceRegistry | Protocol: Compliance | #6366f1 |
| VaultProofNFT | RWA: VaultProof NFT | #8b5cf6 |
| CollateralManager | RWA: Collateral Manager | #8b5cf6 |
| UnyUSDStablecoin | Stablecoin: UnyUSD | #ec4899 |
| FractionalRWA | RWA: Fractional Assets | #8b5cf6 |
| TLDRegistry | TLD: Registry | #f59e0b |
| TLDMasterNFT | TLD: Master NFTs | #f59e0b |
| FranchiseSlotNFT | TLD: Franchise Slots | #f59e0b |
| RevenueRouter | xContract: Revenue Router | #10b981 |

### Step 3: Create Contract Registry Page

Add a custom page listing all core contracts:

```bash
# Create custom page in Blockscout
vim /root/blockscout/custom-pages/contracts-registry.html
```

```html
<!DOCTYPE html>
<html>
<head>
  <title>Unykorn Protocol Contracts</title>
  <style>
    .contract-card {
      background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
      border-radius: 8px;
      padding: 20px;
      margin: 10px 0;
      color: white;
    }
  </style>
</head>
<body>
  <h1>🦄 Unykorn Protocol Contracts</h1>
  
  <h2>Core Protocol</h2>
  <div class="contract-card">
    <h3>SystemConfig</h3>
    <code>0x[ADDRESS]</code>
    <p>Central registry and access control</p>
  </div>
  
  <!-- Add all contracts -->
</body>
</html>
```

---

## Phase 3: TLD & NFT Integration (2-3 hours)

### Step 1: Deploy TLD Contracts

```bash
# From UnyKorn-L1 repo
cd c:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337

# Deploy TLD system
npx hardhat run scripts/deploy/tld/01_deploy_tld_system.js --network unykorn
npx hardhat run scripts/deploy/tld/02_seed_tlds.js --network unykorn
npx hardhat run scripts/deploy/tld/03_seed_franchises.js --network unykorn
```

### Step 2: Configure NFT Metadata

Blockscout automatically detects ERC-721/1155 tokens and shows **Inventory** tabs.

Ensure your NFT contracts return proper `tokenURI`:

```solidity
function tokenURI(uint256 tokenId) public view returns (string) {
  return string(abi.encodePacked(
    "https://metadata.unykorn.org/tld/",
    Strings.toString(tokenId)
  ));
}
```

Metadata JSON format:

```json
{
  "name": ".ai TLD Master",
  "description": "Artificial Intelligence vertical - Master franchise rights",
  "image": "https://assets.unykorn.org/tlds/ai.svg",
  "attributes": [
    {"trait_type": "Category", "value": "Technology"},
    {"trait_type": "Status", "value": "Available"},
    {"trait_type": "Max Franchises", "value": "50"},
    {"trait_type": "Premium", "value": "Yes"},
    {"trait_type": "Soulbound", "value": "Yes"}
  ]
}
```

### Step 3: Enable Soulbound Badges

Add custom CSS to show soulbound indicators:

```css
/* In Blockscout custom CSS */
.token-instance[data-soulbound="true"]::before {
  content: "🔒 SOULBOUND";
  background: #ef4444;
  color: white;
  padding: 4px 8px;
  border-radius: 4px;
  font-size: 12px;
  font-weight: bold;
  margin-right: 8px;
}
```

---

## Phase 4: Name Service Integration (3-4 hours)

### Step 1: Deploy Name Resolver Contract

```solidity
// contracts/UNS.sol - Unykorn Name Service
contract UnykornNameService {
  mapping(bytes32 => address) public names;
  mapping(address => string) public reverseNames;
  
  function registerName(string memory name, address owner) external {
    bytes32 node = keccak256(abi.encodePacked(name));
    names[node] = owner;
    reverseNames[owner] = name;
  }
  
  function resolve(string memory name) external view returns (address) {
    return names[keccak256(abi.encodePacked(name))];
  }
  
  function reverseLookup(address addr) external view returns (string memory) {
    return reverseNames[addr];
  }
}
```

### Step 2: Create Name Resolution API

```javascript
// /root/blockscout/api/resolve-name.js
const ethers = require('ethers');

const UNS_ADDRESS = '0x...';
const UNS_ABI = [...];

app.get('/api/resolve-name/:address', async (req, res) => {
  const { address } = req.params;
  
  try {
    const provider = new ethers.JsonRpcProvider('https://rpc.unykorn.org');
    const uns = new ethers.Contract(UNS_ADDRESS, UNS_ABI, provider);
    
    const name = await uns.reverseLookup(address);
    
    if (name) {
      res.json({
        address,
        name,
        display: `${name}.unykorn`,
        link: `/name/${name}`
      });
    } else {
      res.json({ address, name: null });
    }
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});
```

### Step 3: Configure Blockscout to Use Name Service

Update `.env`:

```env
NEXT_PUBLIC_ADDRESS_USERNAME_TAG={
  "api_url":"https://scan.unykorn.org/api/resolve-name",
  "tag_icon":"https://scan.unykorn.org/static/uns-icon.svg",
  "tag_bg_color":"#6366f1",
  "tag_text_color":"#ffffff"
}
```

**Result:** Address pages will show:
- `atlanta.nil.ai (Franchise Operator)` instead of `0x1234...5678`
- Clickable badges linking to name detail pages

---

## Phase 5: Custom Analytics Pages (4-6 hours)

### Create RWA Dashboard

```bash
mkdir -p /root/blockscout/custom-pages/rwa
vim /root/blockscout/custom-pages/rwa/dashboard.tsx
```

```typescript
// RWA Dashboard - shows TVL, vaults, collateral
import { useEffect, useState } from 'react';
import { ethers } from 'ethers';

export default function RWADashboard() {
  const [tvl, setTVL] = useState('0');
  const [vaults, setVaults] = useState([]);
  
  useEffect(() => {
    async function fetchData() {
      const provider = new ethers.JsonRpcProvider('https://rpc.unykorn.org');
      const collateralManager = new ethers.Contract(
        '0x...', // CollateralManager address
        COLLATERAL_ABI,
        provider
      );
      
      const totalTVL = await collateralManager.getTotalValueLocked();
      setTVL(ethers.formatEther(totalTVL));
      
      // Fetch vault data...
    }
    
    fetchData();
  }, []);
  
  return (
    <div className="rwa-dashboard">
      <h1>🏦 RWA Vault Dashboard</h1>
      
      <div className="stats-grid">
        <div className="stat-card">
          <h3>Total TVL</h3>
          <p className="stat-value">${Number(tvl).toLocaleString()}</p>
        </div>
        
        <div className="stat-card">
          <h3>Active Vaults</h3>
          <p className="stat-value">{vaults.length}</p>
        </div>
      </div>
      
      <div className="vaults-list">
        {vaults.map(vault => (
          <VaultCard key={vault.id} vault={vault} />
        ))}
      </div>
    </div>
  );
}
```

### Create Validator Economics Page

```typescript
// Shows validators with TLD assignments and revenue
export default function ValidatorsPage() {
  return (
    <div className="validators-page">
      <h1>⚡ Validator Network</h1>
      
      <table className="validators-table">
        <thead>
          <tr>
            <th>Validator</th>
            <th>Assigned TLDs</th>
            <th>Franchises</th>
            <th>Volume Routed</th>
            <th>APY</th>
            <th>Status</th>
          </tr>
        </thead>
        <tbody>
          <tr>
            <td>
              <a href="/address/0x...">Validator #0</a>
            </td>
            <td>
              <span className="tld-badge">.ai</span>
              <span className="tld-badge">.nil</span>
            </td>
            <td>23</td>
            <td>$4.2M</td>
            <td>18.5%</td>
            <td><span className="status-active">Active</span></td>
          </tr>
          <!-- More validators -->
        </tbody>
      </table>
    </div>
  );
}
```

---

## Phase 6: Integration with TLD Dashboard (1 hour)

### Link from Blockscout to TLD Dashboard

Update Blockscout menu to include TLD dashboard:

```env
NEXT_PUBLIC_MENU_ITEMS=[
  ...,
  {"text":"TLD Networks","url":"http://localhost:3001","external":false}
]
```

### Embed TLD Dashboard in Iframe

Create custom page:

```html
<!-- /root/blockscout/custom-pages/tld-embed.html -->
<!DOCTYPE html>
<html>
<head>
  <title>TLD Networks</title>
  <style>
    iframe {
      width: 100%;
      height: 100vh;
      border: none;
    }
  </style>
</head>
<body>
  <iframe src="http://localhost:3001"></iframe>
</body>
</html>
```

---

## Phase 7: Deploy & Verify (30 minutes)

### Deployment Script

```bash
# Run comprehensive deployment
bash DEPLOY_BLOCKSCOUT_ENHANCEMENTS.sh
```

### Post-Deployment Checklist

- [ ] Logo appears in header
- [ ] Custom menu items visible
- [ ] Core contracts verified and tagged
- [ ] TLD NFTs show in Tokens list with Inventory tab
- [ ] Name service resolves addresses to franchise names
- [ ] RWA dashboard accessible at `/apps/rwa-dashboard`
- [ ] Validators page shows TLD assignments
- [ ] TLD dashboard embedded at `/tld`

### Verification Commands

```bash
# Check frontend is running
curl https://scan.unykorn.org

# Verify API endpoints
curl https://scan.unykorn.org/api/resolve-name/0x...

# Check contract tags
curl https://scan.unykorn.org/api/v1/tags
```

---

## Maintenance

### Update Contract Addresses

After deploying new contracts:

1. Update `blockscout.env.unykorn` with new addresses
2. Restart Blockscout: `docker-compose restart`
3. Re-verify contracts
4. Update public tags

### Add New TLDs

When new TLDs are minted:

1. Name service automatically picks them up
2. Update TLD dashboard config
3. Add to featured tokens if premium

---

## Support

- **Blockscout Docs:** https://docs.blockscout.com
- **Unykorn Docs:** `docs/TLD_SYSTEM_ARCHITECTURE.md`
- **Issues:** GitHub Issues on UnyKorn-L1 repo

---

Built with ❤️ for Unykorn Sovereign L1
