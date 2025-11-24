# 🦄 Unykorn L1 Unified Explorer

**One Badass Explorer™** - Complete visibility into Unykorn L1's sovereign blockchain, TLD system, franchise economy, and partner protocols.

---

## 🎯 Overview

The Unykorn Unified Explorer provides **four layers of transparency**:

### Layer 1: Chain Health 🔗
- Block production & validators
- Transaction throughput & gas metrics
- Network health & consensus status
- **Tool**: Blockscout core explorer

### Layer 2: Domain System 🌐
- 155+ industry-specific TLDs
- TLD ownership & franchise slots
- Domain registration & subdomain marketplace
- **Tool**: TLD Dashboard

### Layer 3: Franchise Economy 🏪
- Active franchise operators
- Revenue distribution (10/5/5/80 split)
- Operator performance metrics
- **Tool**: Franchise tracking dashboard

### Layer 4: Partner Rails 🤝
- Optima Brands (OPUSD stablecoin)
- Optima-X (KYC/AML compliance)
- Privacy layer contracts
- **Tool**: Partner protocol registry

---

## 🚀 Quick Start

### Access the Explorer

**Production URLs** (via Cloudflare Tunnel):
```
Block Explorer:  https://scan.unykorn.org
TLD Dashboard:   https://tld.unykorn.org  
Control Deck:    https://tld.unykorn.org/control-deck
```

**Direct Access** (EC2 instance):
```
Block Explorer:  http://3.226.97.70:4000
TLD Dashboard:   http://3.226.97.70:3001
Control Deck:    http://3.226.97.70:3001/control-deck
```

### Deploy the Complete Stack

From your local machine:

```powershell
# 1. Package the TLD dashboard
cd blockscout-tld-dashboard
tar -czf tld-dashboard.tar.gz *

# 2. Upload files to server
scp -i "path/to/key.pem" tld-dashboard.tar.gz ubuntu@3.226.97.70:/tmp/
scp -i "path/to/key.pem" explorer/config/contracts.json ubuntu@3.226.97.70:/tmp/
scp -i "path/to/key.pem" explorer/config/tlds-with-contracts.json ubuntu@3.226.97.70:/tmp/
scp -i "path/to/key.pem" DEPLOY_UNIFIED_EXPLORER.sh ubuntu@3.226.97.70:/tmp/

# 3. SSH and deploy
ssh -i "path/to/key.pem" ubuntu@3.226.97.70
sudo bash /tmp/DEPLOY_UNIFIED_EXPLORER.sh
```

---

## 📊 Architecture

### Component Stack

```
┌─────────────────────────────────────────────────┐
│                                                 │
│         🦄 CONTROL DECK (Unified View)         │
│                                                 │
│  Aggregates: Chain + TLDs + Franchises + RWA   │
│                                                 │
└────────────┬────────────────────────┬───────────┘
             │                        │
     ┌───────▼────────┐      ┌────────▼─────────┐
     │                │      │                  │
     │   BLOCKSCOUT   │      │  TLD DASHBOARD   │
     │                │      │                  │
     │ scan.unykorn   │      │  tld.unykorn     │
     │                │      │                  │
     └───────┬────────┘      └────────┬─────────┘
             │                        │
     ┌───────▼────────────────────────▼─────────┐
     │                                           │
     │         UNYKORN L1 BESU RPC :8545        │
     │                                           │
     │  TLDRegistry • FranchiseSlots • Partners │
     │                                           │
     └───────────────────────────────────────────┘
```

### Data Flow

1. **Blockscout** reads chain data directly from Besu RPC
2. **TLD Dashboard** queries:
   - On-chain TLD contracts (ownership, franchises)
   - Config files (categories, descriptions, metadata)
   - Blockscout API (contract verification, holders)
3. **Control Deck** aggregates both sources into unified view

---

## 📁 File Structure

```
unykorn-mainnet-1337/
├── blockscout-tld-dashboard/         # Next.js TLD Dashboard
│   ├── pages/
│   │   ├── index.tsx                 # TLD grid view
│   │   ├── control-deck.tsx          # Unified control panel
│   │   ├── api/
│   │   │   ├── tlds.ts               # TLD data API
│   │   │   ├── franchises.ts         # Franchise API
│   │   │   └── tlds/[label].ts       # Single TLD detail
│   ├── styles/                       # Tailwind CSS
│   ├── docker-compose.yml
│   └── Dockerfile
│
├── explorer/
│   └── config/
│       ├── contracts.json            # System contract registry
│       └── tlds-with-contracts.json  # TLD → contract mapping
│
├── config/
│   ├── tlds.json                     # Base TLD metadata
│   └── franchises.json               # Franchise definitions
│
└── DEPLOY_UNIFIED_EXPLORER.sh        # One-command deployment
```

---

## 🔧 Configuration

### System Contracts Registry

Edit `explorer/config/contracts.json` to add deployed contracts:

```json
{
  "tld_system": [
    {
      "name": "TLDRegistry",
      "address": "0xYOUR_REGISTRY_ADDRESS",
      "type": "Registry Contract",
      "category": "TLD System"
    }
  ]
}
```

### TLD Contract Mapping

Edit `explorer/config/tlds-with-contracts.json`:

```json
[
  {
    "label": ".oil",
    "rootContract": "0xDEPLOYED_OIL_ROOT_ADDRESS",
    "registryContract": "0xTLD_REGISTRY_ADDRESS",
    "status": "sold",
    "maxFranchises": 25,
    "franchisesIssued": 3
  }
]
```

### Environment Variables

TLD Dashboard (`.env`):

```bash
NEXT_PUBLIC_RPC_URL=http://3.226.97.70:8545
NEXT_PUBLIC_TLD_REGISTRY=0x0000000000000000000000000000000000001337
NEXT_PUBLIC_BLOCKSCOUT_URL=http://localhost:4000
```

---

## 🎨 UI Features

### Control Deck (`/control-deck`)

**Purpose**: Single-pane-of-glass view for investors, operators, and auditors

**Sections**:
- ⛓️ **Layer 1**: Chain health (block height, validators, TPS)
- 🌐 **Layer 2**: TLD system (total, premium, active, revenue)
- 🏪 **Layer 3**: Franchise economy (operators, revenue split)
- 🤝 **Layer 4**: Partner protocols (Optima, privacy layer)
- ⭐ **Featured TLDs**: Quick access to key domains (.oil, .real, .ai)
- 🔗 **Quick Links**: Explorer, GitHub, Genesis contracts

**Design**: 
- Dark mode gradient (indigo → purple → pink)
- Glassmorphism cards with backdrop blur
- Real-time stats (10s refresh via SWR)
- Responsive grid layout (1920px max width)

### TLD Dashboard (`/`)

**Purpose**: Browse and filter all 155+ TLDs

**Features**:
- 📊 Category filters (tech, energy, sports, finance, etc.)
- 🎯 Status filters (available, sold, coming soon)
- ⭐ Premium-only toggle
- 🔍 Search by label
- 📈 Stats: total TLDs, premium count, franchise count, volume

**Card Details**:
- TLD label & symbol
- Category badge
- Status indicator (sold/available)
- Description
- Franchise stats (issued / max)
- Link to Blockscout contract page

---

## 🚀 Deployment Scenarios

### Scenario 1: First-Time Deployment

```bash
# Everything from scratch
sudo bash /tmp/DEPLOY_UNIFIED_EXPLORER.sh
```

**What happens**:
1. Installs system contracts registry
2. Installs TLD configuration
3. Deploys Blockscout core (5 containers)
4. Builds TLD Dashboard (Next.js)
5. Starts TLD Dashboard container (port 3001)
6. Verifies all services

### Scenario 2: Update TLD Data Only

```bash
# Just refresh TLD/franchise configs
scp tlds-with-contracts.json server:/tmp/
ssh server "sudo cp /tmp/tlds-with-contracts.json /root/explorer/config/"
ssh server "cd /root/blockscout-tld-dashboard && sudo docker compose restart"
```

### Scenario 3: Redeploy TLD Dashboard

```bash
# Rebuild dashboard with new code
cd blockscout-tld-dashboard
tar -czf tld-dashboard.tar.gz *
scp tld-dashboard.tar.gz server:/tmp/
ssh server "sudo rm -rf /root/blockscout-tld-dashboard"
ssh server "sudo tar -xzf /tmp/tld-dashboard.tar.gz -C /root/blockscout-tld-dashboard"
ssh server "cd /root/blockscout-tld-dashboard && sudo npm run build && sudo docker compose up -d --build"
```

### Scenario 4: Add New TLD After Deployment

```bash
# 1. Deploy TLD contract on-chain
npm run deploy-tld -- --label oil --symbol OIL

# 2. Update config with deployed address
# Edit: explorer/config/tlds-with-contracts.json
# Add: { "label": ".oil", "rootContract": "0x...", ... }

# 3. Restart TLD Dashboard to pick up changes
ssh server "cd /root/blockscout-tld-dashboard && sudo docker compose restart"
```

---

## 🧪 Testing

### Local Development

```bash
cd blockscout-tld-dashboard
npm run dev
```

Open:
- http://localhost:3001 - TLD Dashboard
- http://localhost:3001/control-deck - Control Deck

### API Endpoints

```bash
# Get all TLDs
curl http://localhost:3001/api/tlds

# Filter by category
curl http://localhost:3001/api/tlds?category=energy

# Get franchises
curl http://localhost:3001/api/franchises

# Get specific TLD
curl http://localhost:3001/api/tlds/oil
```

---

## 🔒 Security Notes

### Contract Registry
- Only include **verified** contracts
- Add compliance levels (SYSTEM, CRITICAL, HIGH, MEDIUM)
- Document all badge definitions

### TLD Data
- Validate contract addresses before deploying
- Use checksummed addresses (0xAbC... not 0xabc...)
- Include `explorerUrl` for easy verification

### Access Control
- Blockscout: Public read-only
- TLD Dashboard: Public read-only
- Contract write operations: Require signatures

---

## 📊 Metrics & Monitoring

### Key Performance Indicators

**Chain Health**:
- Block production rate (target: 5s)
- Validator uptime (target: 99.9%)
- Transaction throughput (capacity: 150 TPS)

**TLD System**:
- TLDs sold vs. available
- Franchise issuance rate
- Total TLD revenue

**Franchise Economy**:
- Active operators
- Revenue per franchise
- Operator retention rate

### Monitoring Tools

```bash
# Check all explorer services
docker ps | grep -E "blockscout|tld"

# View TLD Dashboard logs
docker logs unykorn-tld-dashboard -f

# Check Blockscout health
curl http://localhost:4000/api/v2/stats

# Check TLD API health
curl http://localhost:3001/api/tlds?category=all
```

---

## 🎓 For Investors & Auditors

### What This Shows

**Transparency**:
- Every contract is labeled, verified, and documented
- Real-time chain health (blocks, validators, gas)
- TLD ownership and franchise economics visible

**Business Model**:
- 155+ industry verticals (TLDs) ready to deploy
- 10/5/5/80 revenue split clearly defined
- Partner integrations (Optima, FTH, etc.) tracked

**Technical Maturity**:
- Professional explorer infrastructure
- API-driven architecture
- Real-time data aggregation
- Mobile-responsive UI

### Key Documents to Review

1. **`CURRENT_STATUS.md`** - Current system state
2. **`explorer/config/contracts.json`** - All system contracts
3. **`config/tlds.json`** - 155 TLD definitions
4. **`config/franchises.json`** - 20 active franchises
5. **Control Deck** - Live system dashboard

---

## 🔗 Quick Links

| Resource | URL |
|----------|-----|
| **Block Explorer** | https://scan.unykorn.org |
| **TLD Dashboard** | https://tld.unykorn.org |
| **Control Deck** | https://tld.unykorn.org/control-deck |
| **GitHub Repo** | https://github.com/kevanbtc/UnyKorn-L1 |
| **Genesis DNA** | https://scan.unykorn.org/address/0x1A6C2CdB34551226ba870cE9D6B276963DC6Ca19 |
| **RPC Endpoint** | http://3.226.97.70:8545 |

---

## 💡 Next Steps

### Phase 2: Enhanced Features

1. **Live RPC Integration**
   - Real block numbers
   - Live TPS calculation
   - Actual franchise counts from contracts

2. **Per-TLD Detail Pages**
   - Subdomain marketplace
   - Franchise operator profiles
   - Revenue charts

3. **Franchise Operator Portal**
   - Claim revenue button
   - Mint subdomains
   - Performance analytics

4. **Partner Protocol Tracking**
   - OPUSD volume & TVL
   - OUSD settlement stats
   - Privacy vault usage

### Phase 3: Mobile App

- React Native app with same data
- Push notifications for new TLD sales
- Franchise operator mobile dashboard

---

**Built with ❤️ for Unykorn L1 - The Sovereign Blockchain for Real-World Assets**
