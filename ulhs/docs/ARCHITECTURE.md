# Unykorn Liquidity Hub System Architecture

## Overview

ULHS is a sovereign, multiclient DeFi protocol inspired by Aave v4's Hub/Spoke architecture. Built natively on Unykorn Layer 1 (Chain ID 1337), it provides isolated liquidity infrastructure for institutional clients, RWA partners, and domain-specific lending markets.

## Core Architecture: Hub/Spoke/Reserve Model

### 1. LiquidityHub (Global Liquidity Pools)

**Purpose:** Central liquidity aggregation and flash loan engines.

**Key Features:**
- **Cross-Spoke Credit Allocation:** Hubs allocate credit lines to Spokes based on risk parameters
- **Flash Liquidity:** Uncollateralized instant credit with same-block repayment
- **Reserve Management:** Per-asset liquidity tracking with supply caps
- **Fee Distribution:** Flash loan fees accrue to Hub liquidity providers

**Example Hubs:**
- **ULH-Stable:** Stablecoin liquidity (USDC, EURC, DAI)
- **ULH-Prime:** Prime assets (ETH, WBTC, blue-chip tokens)
- **ULH-Celtic:** Celtic Bank exclusive liquidity
- **ULH-RWA:** Real-world assets (GOLD, OIL, REAL ESTATE tokens)

**Code Reference:** `contracts/hubs/LiquidityHub.sol`

---

### 2. SpokeBase (Client-Specific Borrowing Engines)

**Purpose:** Isolated lending domains with custom risk parameters and compliance rules.

**Key Features:**
- **Isolated Risk:** Each Spoke operates independently (Celtic borrowers don't affect FTH borrowers)
- **Custom Compliance:** Per-Spoke KYC/AML rules (e.g., CelticSpoke requires Celtic Bank verification)
- **Multi-Hub Borrowing:** Spokes can draw credit from multiple Hubs
- **Health Factor Tracking:** Real-time collateralization monitoring per borrower

**Example Spokes:**
- **CelticSpoke:** Celtic Bank clients only, USDC/EURC/GOLD assets
- **FTHSpoke:** FTH/FTHB clients, USDC/FTHB/OIL assets
- **OilSpoke:** Oil & Gas sector, OIL/USDC assets
- **GoldSpoke:** Gold-backed stablecoin, GOLD/USDC assets

**Code Reference:** `contracts/spokes/SpokeBase.sol`

---

### 3. ReservePool (Per-Asset Liquidity Tracking)

**Purpose:** Track supply, borrow, and interest accrual for each asset.

**Key Features:**
- **Dynamic Interest Rates:** Utilization-based APY calculations
- **Debt Shares Model:** Efficient debt tracking with accrued interest
- **Reserve Factor:** Protocol revenue from interest spread
- **Supply/Borrow Caps:** Risk-adjusted limits per asset

**Code Reference:** `contracts/reserves/ReservePool.sol` (planned implementation)

---

### 4. AssetRegistry (Global Asset Definitions)

**Purpose:** Single source of truth for asset metadata and oracle configuration.

**Key Features:**
- **Oracle Integration:** Chainlink price feeds for each asset
- **Volatility Index:** Risk scoring (0-10000 scale)
- **Hub/Spoke Permissions:** Granular asset whitelisting
- **Symbol Lookup:** Human-readable asset discovery

**Code Reference:** `contracts/assets/AssetRegistry.sol`

---

### 5. ProofOfFundsRegistry (PoF Attestations)

**Purpose:** Cryptographic proof that assets are backed by real-world reserves.

**Key Features:**
- **IPFS Hash Storage:** Audit reports stored on IPFS, hashes on-chain
- **Merkle Root Proofs:** Efficient batch verification of reserves
- **Attestation Signatures:** Third-party auditor signatures
- **Historical Tracking:** All PoF records preserved for transparency

**Example PoF Use Cases:**
- **GOLD Token:** Monthly physical gold audit report (IPFS hash)
- **OIL Token:** Storage facility inventory merkle root
- **USDC:** Circle reserve attestation signature

**Code Reference:** `contracts/pof/ProofOfFundsRegistry.sol`

---

### 6. ComplianceRegistry (KYC/AML Whitelist)

**Purpose:** Manage user permissions for supply and borrow operations.

**Key Features:**
- **Granular Permissions:** Separate `canSupply` and `canBorrow` flags
- **KYC Provider Tracking:** Record which provider verified user
- **Compliance Tiers:** Basic, Verified, Institutional levels
- **Batch Operations:** Efficient multi-user updates

**Code Reference:** `contracts/compliance/ComplianceRegistry.sol`

---

## Data Flow

### Supply Flow

```
User → ComplianceRegistry (check canSupply)
     → SpokeBase.depositCollateral()
     → Transfer ERC20 to Spoke
     → Update user collateral balance
     → Recalculate health factor
```

### Borrow Flow

```
User → ComplianceRegistry (check canBorrow)
     → SpokeBase.borrow()
     → Check health factor (must be >= 1.0)
     → LiquidityHub.allocateCreditToSpoke()
     → Transfer assets from Hub to Spoke
     → Transfer assets from Spoke to User
     → Update debt balance
```

### Flash Loan Flow

```
User → LiquidityHub.executeFlashLoan()
     → Check available liquidity
     → Transfer assets to Receiver contract
     → Receiver.executeOperation() (user logic)
     → Verify repayment + fee
     → Accrue fee to Hub liquidity
```

### Liquidation Flow

```
Liquidator → SpokeBase.liquidate()
          → Check borrower health factor (< 1.0)
          → Calculate collateral seizure + bonus
          → Transfer debt payment from Liquidator
          → LiquidityHub.returnCreditFromSpoke()
          → Transfer collateral to Liquidator
```

---

## Security Model

### Access Control Roles

**DEFAULT_ADMIN_ROLE:**
- Contract upgrade authorization (UUPS)
- Role management

**OPERATOR_ROLE:**
- Configure risk parameters (LTV, liquidation threshold)
- Add/remove supported assets
- Pause/unpause contracts

**SPOKE_ROLE:**
- Allocated to Spoke contracts by Hub
- Allows credit allocation/return operations

**LIQUIDATOR_ROLE:**
- Execute liquidations on undercollateralized positions

**POF_PROVIDER_ROLE:**
- Register Proof-of-Funds attestations

**COMPLIANCE_OPERATOR_ROLE:**
- Update user KYC/AML status

### Circuit Breakers

- **Pausable:** Emergency pause for all Hubs and Spokes
- **Supply Caps:** Per-asset maximum supply limits
- **Borrow Caps:** Per-asset maximum borrow limits
- **Credit Limits:** Per-Spoke maximum credit from each Hub

### Upgrade Safety

- **UUPS Pattern:** Logic separation, storage preservation
- **Timelock (planned):** 48-hour delay for upgrades
- **Multi-sig (planned):** 3-of-5 governance approval

---

## Deployment Strategy

### Phase 1: Core Infrastructure
1. Deploy HubRegistry, AssetRegistry, ProofOfFundsRegistry, ComplianceRegistry
2. Deploy initial LiquidityHub (ULH-Stable)
3. Register USDC, EURC, DAI assets

### Phase 2: Client Spokes
1. Deploy CelticSpoke (Celtic Bank)
2. Deploy FTHSpoke (FTH/FTHB)
3. Configure credit lines and risk parameters

### Phase 3: Expansion
1. Deploy ULH-Prime, ULH-RWA Hubs
2. Deploy OilSpoke, GoldSpoke
3. Integrate Chainlink oracles for all assets

### Phase 4: Cross-Chain Bridges (Future)
1. XRPL bridge for cross-ledger liquidity
2. Polygon/Avalanche bridges for EVM interoperability
3. Stellar/Cosmos bridges for institutional settlement

---

## Performance Considerations

**Gas Optimization:**
- Use mappings over arrays for user data
- Batch operations for multi-user updates
- Minimal storage writes (use events for historical data)

**Scalability:**
- Each Spoke is independent (horizontal scaling)
- Off-chain indexers for GraphQL/REST APIs
- Event-driven architecture for real-time updates

**Oracle Latency:**
- Chainlink price feeds updated every 0.5% deviation
- Fallback oracles for critical assets
- Price staleness checks (max 1-hour delay)

---

## Future Enhancements

1. **Governance Token (ULHS):**
   - Vote on risk parameters, new Hubs/Spokes
   - Staking for protocol revenue sharing

2. **Algorithmic Interest Rates:**
   - AI-driven utilization curves
   - Dynamic LTV based on market volatility

3. **Cross-Chain Liquidity:**
   - Bridge ULHS to Polygon, Avalanche, Arbitrum
   - Unified liquidity across EVM chains

4. **Institutional Vaults:**
   - Private Spokes for single institutions
   - Custom compliance rules per vault

5. **Real-World Asset Integration:**
   - Tokenized real estate (REAL token)
   - Invoice financing (INVOICE token)
   - Carbon credits (CARBON token)

---

**Built on Unykorn Layer 1 | Chain ID: 1337 | RPC: https://rpc.unykorn.org**
