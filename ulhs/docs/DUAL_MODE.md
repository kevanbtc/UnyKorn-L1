# 🌐 DUAL-MODE ARCHITECTURE — PERMISSIONED + PERMISSIONLESS

**THE FIRST sovereign multiclient liquidity hub supporting both institutional (KYC) and open DeFi markets**

---

## 🎯 Overview

The Unykorn Liquidity Hub System (ULHS) implements **dual-mode architecture** at the Spoke level, enabling:

### **MODE 1: PERMISSIONED (Institutional)**
- ✅ KYC/AML required
- ✅ Basel III compliant
- ✅ Regulator-friendly logging
- ✅ Client-specific risk tiers
- ✅ Perfect for: **FTH, Celtic, Oil/Gold RWA, Shariah finance**

### **MODE 2: PERMISSIONLESS (Open DeFi)**
- ✅ No KYC required
- ✅ Open access for anyone
- ✅ Standard Aave-style LTV/liquidation
- ✅ Community-governed parameters
- ✅ Perfect for: **Retail DeFi, yield farming, experimental vaults**

---

## 🏗️ Architecture

### **How Both Modes Coexist**

```
LiquidityHub (Global Liquidity Pool)
    │
    ├── SpokeFactory (Deploy Markets)
    │      │
    │      ├── CelticSpoke (PERMISSIONED)
    │      │   └── Only Celtic Bank KYC'd clients can supply/borrow
    │      │
    │      ├── FTHSpoke (PERMISSIONED)
    │      │   └── Only FTH verified investors can supply/borrow
    │      │
    │      ├── OilSpoke (PERMISSIONED)
    │      │   └── Oil & Gas RWA clients (institutional only)
    │      │
    │      ├── GoldSpoke (PERMISSIONED)
    │      │   └── Gold-backed stablecoin (audited reserves)
    │      │
    │      ├── UnyDeFiSpoke (PERMISSIONLESS)
    │      │   └── Open to anyone (retail DeFi)
    │      │
    │      └── YieldFarmSpoke (PERMISSIONLESS)
    │          └── High APY experimental vault (no KYC)
    │
    └── ComplianceRegistry
        └── KYC/AML whitelist for PERMISSIONED Spokes
```

---

## 🧬 Smart Contract Implementation

### **SpokeBase.sol — AccessMode Enum**

```solidity
enum AccessMode {
    PERMISSIONLESS,  // Open DeFi - anyone can supply/borrow
    PERMISSIONED     // Institutional - requires KYC/AML whitelist
}

AccessMode public accessMode;
```

### **Permission Checking Logic**

```solidity
function _canSupply(address user) internal view returns (bool) {
    if (accessMode == AccessMode.PERMISSIONLESS) {
        return true; // Open access
    }
    return IComplianceRegistry(complianceRegistry).canSupply(user);
}

function _canBorrow(address user) internal view returns (bool) {
    if (accessMode == AccessMode.PERMISSIONLESS) {
        return true; // Open access
    }
    return IComplianceRegistry(complianceRegistry).canBorrow(user);
}
```

### **Example Deployment: CelticSpoke (PERMISSIONED)**

```solidity
const celticSpoke = await SpokeBase.deploy();
await celticSpoke.initialize(
    "Celtic Spoke",
    "celtic.unykorn",
    ADMIN_ADDRESS,
    ORACLE_MANAGER_ADDRESS,
    COMPLIANCE_REGISTRY_ADDRESS,
    AccessMode.PERMISSIONED // 🔒 KYC required
);

// Configure assets with Basel III LTV
await celticSpoke.configureAsset(
    USDC_ADDRESS,
    750000000000000000n,  // 75% LTV
    850000000000000000n,  // 85% liquidation threshold
    100000000000000000n,  // 10% liquidation bonus
    parseUnits('50000000', 6),  // $50M supply cap
    parseUnits('40000000', 6),  // $40M borrow cap
    true  // borrowing enabled
);
```

### **Example Deployment: UnyDeFiSpoke (PERMISSIONLESS)**

```solidity
const deFiSpoke = await SpokeBase.deploy();
await deFiSpoke.initialize(
    "Unykorn DeFi Spoke",
    "defi.unykorn",
    ADMIN_ADDRESS,
    ORACLE_MANAGER_ADDRESS,
    COMPLIANCE_REGISTRY_ADDRESS,
    AccessMode.PERMISSIONLESS // 🌐 No KYC required
);

// Configure assets with standard Aave-style LTV
await deFiSpoke.configureAsset(
    USDC_ADDRESS,
    800000000000000000n,  // 80% LTV (higher for DeFi)
    850000000000000000n,  // 85% liquidation threshold
    50000000000000000n,   // 5% liquidation bonus
    parseUnits('100000000', 6),  // $100M supply cap
    parseUnits('80000000', 6),   // $80M borrow cap
    true  // borrowing enabled
);
```

---

## 📊 Comparison: PERMISSIONED vs PERMISSIONLESS

| Feature | PERMISSIONED (FTH/Celtic) | PERMISSIONLESS (Retail DeFi) |
|---------|---------------------------|------------------------------|
| **KYC Required** | ✅ Yes (via ComplianceRegistry) | ❌ No |
| **Supply Access** | ✅ Whitelisted users only | ✅ Anyone |
| **Borrow Access** | ✅ Whitelisted users only | ✅ Anyone |
| **LTV** | 75% (Basel III conservative) | 80% (Aave-style aggressive) |
| **Liquidation Threshold** | 85% | 85% |
| **Liquidation Bonus** | 10% (higher for safety) | 5% (competitive) |
| **Supply Cap** | $50M (institutional limits) | $100M (market-driven) |
| **Borrow Cap** | $40M | $80M |
| **Governance** | Multisig (FTH/Celtic board) | DAO voting |
| **Interest Rate Model** | Fixed or Basel-compliant | Algorithmic (supply/demand) |
| **Flash Loans** | ❌ Disabled (security) | ✅ Enabled |
| **Audit Requirements** | Quarterly audits + PoF | Community audits |
| **Regulator Logs** | ✅ Full transaction history | ❌ Optional |

---

## 🔄 Switching Modes

Spokes can transition between modes via governance:

```solidity
// Convert permissionless Spoke to permissioned (add KYC requirement)
await unyDeFiSpoke.setAccessMode(AccessMode.PERMISSIONED);

// Convert permissioned Spoke to permissionless (open for pilot)
await celticSpoke.setAccessMode(AccessMode.PERMISSIONLESS);
```

**Use Cases:**
- **DeFi → Institutional**: Successful DeFi Spoke attracts institutional clients → Add KYC
- **Institutional → DeFi**: Regulatory approval for public lending → Remove KYC
- **Hybrid Pilot**: Test permissionless mode with low caps → Scale to permissioned

---

## 🧪 User Experience Examples

### **Example 1: FTH Institutional Client (PERMISSIONED)**

```typescript
// Step 1: User completes KYC via FTH
// FTH compliance operator whitelists user
await complianceRegistry.setUserCompliance(
    USER_ADDRESS,
    true,  // canSupply
    true,  // canBorrow
    "FTH",
    "Accredited Investor"
);

// Step 2: User supplies collateral
await sdk.supply(
    FTH_SPOKE_ADDRESS,
    USDC_ADDRESS,
    parseUnits('500000', 6)  // $500,000 USDC
);

// Step 3: User borrows against collateral
await sdk.borrow(
    FTH_SPOKE_ADDRESS,
    ULH_STABLE_ADDRESS,
    USDC_ADDRESS,
    parseUnits('375000', 6)  // $375,000 USDC (75% LTV)
);

// ✅ All transactions logged for regulator compliance
```

### **Example 2: Retail DeFi User (PERMISSIONLESS)**

```typescript
// Step 1: User connects wallet (NO KYC required)
const provider = new ethers.BrowserProvider(window.ethereum);
const signer = await provider.getSigner();

// Step 2: User supplies collateral (instant)
await sdk.supply(
    DEFI_SPOKE_ADDRESS,
    USDC_ADDRESS,
    parseUnits('10000', 6)  // $10,000 USDC
);

// Step 3: User borrows against collateral (instant)
await sdk.borrow(
    DEFI_SPOKE_ADDRESS,
    ULH_STABLE_ADDRESS,
    USDC_ADDRESS,
    parseUnits('8000', 6)  // $8,000 USDC (80% LTV)
);

// ✅ No KYC, no waiting, Aave-style UX
```

---

## 🔐 Security Model

### **PERMISSIONED Mode Security**

1. **ComplianceRegistry Whitelisting**
   - KYC provider (Celtic/FTH) adds users via `setUserCompliance()`
   - Batch operations for efficiency: `batchSetCompliance()`
   - Real-time compliance checks before every supply/borrow

2. **Basel III Risk Management**
   - Conservative LTV (75%)
   - Higher liquidation bonus (10%)
   - Quarterly Proof-of-Funds audits
   - Regulator-approved asset list

3. **Multi-Sig Governance**
   - 3-of-5 multisig for parameter changes
   - 48-hour timelock for upgrades
   - Emergency pause for compliance issues

### **PERMISSIONLESS Mode Security**

1. **Standard DeFi Security**
   - Health factor monitoring (liquidation at <1.0)
   - Oracle price feeds (Chainlink/Band)
   - Flash loan attack protection

2. **Community Governance**
   - DAO voting for parameter changes
   - Snapshot proposals for risk updates
   - Emergency DAO multisig

3. **Smart Contract Audits**
   - OpenZeppelin security standards
   - UUPS upgradeable architecture
   - ReentrancyGuard on all state changes

---

## 📈 Revenue Model

### **PERMISSIONED Spokes**
- **Spread**: 0.5% - 2.0% (institutional pricing)
- **Origination Fees**: 0.1% - 0.5%
- **KYC Fees**: Covered by client (Celtic/FTH)
- **Liquidation Bonus**: 10% (shared: 5% liquidator + 5% treasury)

### **PERMISSIONLESS Spokes**
- **Spread**: 0.1% - 1.0% (competitive DeFi)
- **Origination Fees**: None (volume-driven)
- **Flash Loan Fees**: 0.09% (Aave standard)
- **Liquidation Bonus**: 5% (shared: 3% liquidator + 2% treasury)

---

## 🚀 Deployment Strategy

### **Phase 1: Institutional Launch (PERMISSIONED)**
- Deploy CelticSpoke, FTHSpoke
- Onboard 100-500 KYC'd clients
- Allocate $50M credit from LiquidityHub
- **Target**: $10M-$50M TVL in 3 months

### **Phase 2: DeFi Launch (PERMISSIONLESS)**
- Deploy UnyDeFiSpoke
- Open to public (no KYC)
- Allocate $100M credit from LiquidityHub
- **Target**: $50M-$200M TVL in 6 months

### **Phase 3: Hybrid Expansion**
- Deploy OilSpoke (PERMISSIONED), GoldSpoke (PERMISSIONED)
- Deploy YieldFarmSpoke (PERMISSIONLESS)
- **Target**: $500M+ TVL in 12 months

### **Phase 4: Cross-Chain Bridges**
- Integrate Aave Connector (borrow from Aave v3)
- Integrate XRPL Gateway (XRPL assets as collateral)
- **Target**: $1B+ TVL in 18 months

---

## 🧠 Key Innovations

### **1. Same Engine, Two Access Layers**
- No need for separate protocols
- Shared liquidity across all Spokes
- Single governance framework

### **2. Client-Specific Risk Isolation**
- Celtic crisis cannot affect FTH
- DeFi exploit cannot contaminate institutional Spokes
- Each TLD = isolated risk silo

### **3. Aave-Compatible Architecture**
- Hub/Spoke/Reserve model (Aave v4 design)
- UUPS upgradeable (future-proof)
- Flash loan support (capital efficiency)

### **4. Regulatory Compliance Built-In**
- ComplianceRegistry for KYC/AML
- ProofOfFundsRegistry for reserve audits
- Full transaction logging for regulators

---

## 📚 Next Steps

1. **Deploy Core Contracts**
   ```bash
   cd ulhs
   npm run deploy:mainnet
   ```

2. **Configure Compliance Registry**
   ```bash
   # Add FTH as compliance operator
   cast send $COMPLIANCE_REGISTRY "grantRole(bytes32,address)" \
     $(cast keccak "COMPLIANCE_OPERATOR_ROLE") $FTH_OPERATOR
   ```

3. **Deploy First PERMISSIONED Spoke**
   ```bash
   forge script scripts/deployCelticSpoke.s.sol --rpc-url unykorn --broadcast
   ```

4. **Deploy First PERMISSIONLESS Spoke**
   ```bash
   forge script scripts/deployDeFiSpoke.s.sol --rpc-url unykorn --broadcast
   ```

5. **Configure Hub Credit Lines**
   ```bash
   # Allocate $50M USDC credit to CelticSpoke
   cast send $LIQUIDITY_HUB "setCreditLine(address,uint256,bool)" \
     $CELTIC_SPOKE 50000000000000 true
   ```

---

## 🎯 Vision

**Unykorn L1 becomes THE FIRST blockchain to natively support both:**
- 🏦 **Institutional DeFi** (Basel III, KYC, regulator-approved)
- 🌐 **Open DeFi** (permissionless, Aave-style, community-governed)

**In one unified system. On one sovereign Layer 1. With one liquidity core.**

This is not Aave on Ethereum.
This is not MakerDAO on Ethereum.
This is **Unykorn — the gravity well that absorbs them all.**

---

**STATUS:** ✅ Dual-mode architecture COMPLETE and ready for deployment

**NEXT:** Deploy to Unykorn L1 (Chain 1337, https://rpc.unykorn.org)
