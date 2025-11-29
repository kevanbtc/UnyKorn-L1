# Unykorn Liquidity Hub System (ULHS)

**THE FIRST sovereign multiclient liquidity hub supporting both institutional (KYC) and open DeFi markets.**

Unykorn Liquidity Hub System is an Aave v4-inspired DeFi protocol built natively on Unykorn Layer 1 (Chain ID 1337). ULHS provides:

- **Dual-Mode Architecture** - PERMISSIONED (institutional KYC) + PERMISSIONLESS (open DeFi)
- **Hub/Spoke/Reserve Model** - Isolated liquidity pools with client-specific borrowing engines
- **Aave Integration** - Access Aave v3 as external liquidity source
- **XRPL Bridge** - Use XRPL trustlines as collateral on Unykorn L1
- **Proof-of-Funds** - IPFS audit reports, Merkle roots, attestation signatures

## 🏗️ Architecture

### Hub/Spoke/Reserve Model + Dual-Mode Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    LiquidityHub (Global Pool)                │
│  - Flash liquidity engine                                    │
│  - Cross-spoke credit allocation                             │
│  - Aave connector (external liquidity)                       │
│  - XRPL gateway (trustline bridge)                           │
└─────────────────┬───────────────────────┬────────────────────┘
                  │                       │
        ┌─────────▼──────────┐   ┌───────▼──────────┐
        │  CelticSpoke       │   │  UnyDeFiSpoke    │
        │  (PERMISSIONED)    │   │  (PERMISSIONLESS)│
        │  - KYC required    │   │  - No KYC        │
        │  - Basel III LTV   │   │  - Aave-style    │
        │  - Celtic clients  │   │  - Anyone        │
        └────────────────────┘   └──────────────────┘
```

**Key Components:**

1. **LiquidityHub** - Global liquidity pools with flash loan engines
2. **SpokeBase** - Dual-mode lending (PERMISSIONED/PERMISSIONLESS)
3. **AssetRegistry** - Global asset definitions and oracle configuration
4. **ProofOfFundsRegistry** - PoF attestations (IPFS/Merkle/Signatures)
5. **ComplianceRegistry** - KYC/AML whitelist for PERMISSIONED Spokes
6. **AaveConnector** - Borrow/supply to Aave v3 (external liquidity)
7. **XRPLGateway** - Bridge XRPL trustlines to Unykorn L1 collateral

## 🚀 Quick Start

### Prerequisites

- Foundry (for Solidity compilation)
- Node.js 18+ (for SDK and APIs)
- Unykorn Layer 1 node access

### Installation

```bash
# Clone repository
git clone https://github.com/unykorn/ulhs.git
cd ulhs

# Install dependencies
npm install

# Compile contracts
forge build

# Run tests
forge test
```

### Deploy to Unykorn L1

```bash
# Set environment variables
export RPC_URL=https://rpc.unykorn.org
export PRIVATE_KEY=your_private_key

# Deploy Hub contracts
forge script scripts/deployHub.ts --rpc-url $RPC_URL --broadcast

# Deploy Spoke contracts (e.g., CelticSpoke)
forge script scripts/deploySpoke.ts --rpc-url $RPC_URL --broadcast
```

## 📚 Documentation

- **[ARCHITECTURE.md](docs/ARCHITECTURE.md)** - System design, Hub/Spoke model, flash liquidity
- **[COMPLIANCE.md](docs/COMPLIANCE.md)** - KYC/AML integration, regulatory considerations
- **[POF.md](docs/POF.md)** - Proof-of-Funds registration, IPFS/Merkle proofs
- **[API.md](docs/API.md)** - GraphQL and REST API references

## 🔌 TypeScript SDK

```typescript
import UnykornLiquiditySDK from '@unykorn/ulhs';
import { ethers } from 'ethers';

const provider = new ethers.JsonRpcProvider('https://rpc.unykorn.org');
const sdk = new UnykornLiquiditySDK(
  provider,
  HUB_REGISTRY_ADDRESS,
  ASSET_REGISTRY_ADDRESS,
  POF_REGISTRY_ADDRESS,
  COMPLIANCE_REGISTRY_ADDRESS
);

// Get all Hubs
const hubs = await sdk.getHubs();

// Supply collateral
const wallet = new ethers.Wallet(PRIVATE_KEY, provider);
await sdk.connect(wallet).supply(SPOKE_ADDRESS, ASSET_ADDRESS, amount);

// Borrow assets
await sdk.connect(wallet).borrow(SPOKE_ADDRESS, HUB_ADDRESS, ASSET_ADDRESS, amount);

// Execute flash loan
await sdk.connect(wallet).executeFlashLoan(HUB_ADDRESS, RECEIVER_ADDRESS, ASSET_ADDRESS, amount, params);
```

## 🌐 GraphQL API

```graphql
query GetHubs {
  hubs {
    address
    name
    hubType
    totalLiquidity
    spokes {
      address
      name
      clientTLD
    }
  }
}

query GetUserPosition($spokeAddress: String!, $userAddress: String!) {
  userPosition(spokeAddress: $spokeAddress, userAddress: $userAddress) {
    totalCollateralUSD
    totalDebtUSD
    healthFactor
  }
}
```

## 🔐 Security Features

- **UUPS Upgradeable Contracts** - Governance-controlled upgrades
- **Access Control** - Role-based permissions (OPERATOR, SPOKE, LIQUIDATOR, POF_PROVIDER, COMPLIANCE_OPERATOR)
- **ReentrancyGuard** - Protection against reentrancy attacks
- **Pausable** - Emergency circuit breakers
- **Compliance-First** - KYC/AML checks before every supply/borrow

## 🏦 Example Deployments

### CelticSpoke (Celtic Bank Clients)
- Compliance: Celtic Bank KYC required
- Assets: USDC, EURC, GOLD
- Credit Line: $50M from ULH-Stable

### FTHSpoke (FTH/FTHB Clients)
- Compliance: FTH KYC + Treasury approval
- Assets: USDC, FTHB, OIL
- Credit Line: $100M from ULH-Prime

### OilSpoke (Oil & Gas RWA)
- Compliance: Energy sector accreditation
- Assets: OIL, USDC
- Credit Line: $200M from ULH-RWA

## 📊 Monitoring

```bash
# Start GraphQL API
npm run api:graphql
# => http://localhost:4000

# Start REST API
npm run api:rest
# => http://localhost:3000
```

## 🛠️ Contract Addresses (Unykorn Mainnet)

| Contract | Address |
|----------|---------|
| HubRegistry | TBD |
| LiquidityHub (Stable) | TBD |
| AssetRegistry | TBD |
| ProofOfFundsRegistry | TBD |
| ComplianceRegistry | TBD |
| CelticSpoke | TBD |
| FTHSpoke | TBD |

## 🤝 Contributing

ULHS is open for institutional partnerships. Contact: partnerships@unykorn.org

## 📜 License

MIT License - See LICENSE file for details

---

**Built on Unykorn Layer 1 | Chain ID: 1337 | RPC: https://rpc.unykorn.org**
