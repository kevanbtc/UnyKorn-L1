# 🔗 AAVE INTEGRATION GUIDE

**How Unykorn L1 absorbs Aave v3 as an external liquidity source**

---

## 🎯 Overview

The **AaveConnector** enables Unykorn LiquidityHubs to:

1. **Supply idle liquidity to Aave** → Earn aToken yield
2. **Borrow from Aave** → Access deep liquidity pools
3. **Execute flash loans from Aave** → Capital-efficient arbitrage
4. **Delegate credit to Spokes** → Institutional clients borrow directly from Aave

**Key Insight:** Aave is not a competitor. Aave becomes a **liquidity satellite** orbiting Unykorn L1.

---

## 🏗️ Architecture

```
Unykorn L1 LiquidityHub
    │
    └── AaveConnector (UUPS upgradeable)
            │
            ├── Supply to Aave → Earn aUSDC yield
            ├── Borrow from Aave → Allocate to Spokes
            ├── Flash loan from Aave → Arbitrage
            └── Repay to Aave → Close positions
```

---

## 🧬 Smart Contract: AaveConnector.sol

### **Key Functions**

#### **1. Supply to Aave (Earn Yield)**

```solidity
function supplyToAave(
    address asset,
    uint256 amount
) external onlyRole(OPERATOR_ROLE) nonReentrant
```

**Example: Hub has $10M idle USDC**

```typescript
// Step 1: Hub supplies $10M USDC to Aave
await aaveConnector.supplyToAave(
    USDC_ADDRESS,
    parseUnits('10000000', 6)
);

// Step 2: AaveConnector receives aUSDC (yield-bearing)
// aUSDC balance grows over time (e.g., 5% APY)

// Step 3: Withdraw anytime
await aaveConnector.withdrawFromAave(
    USDC_ADDRESS,
    ethers.MaxUint256  // Withdraw full balance
);
```

**Benefits:**
- Hub earns yield on idle liquidity
- No opportunity cost for unused funds
- Aave's aTokens auto-compound

---

#### **2. Borrow from Aave (Access Liquidity)**

```solidity
function borrowFromAave(
    address asset,
    uint256 amount,
    uint256 interestRateMode  // 1 = Stable, 2 = Variable
) external onlyRole(OPERATOR_ROLE) nonReentrant
```

**Example: Hub needs $50M USDC for Spoke allocation**

```typescript
// Step 1: Hub borrows $50M USDC from Aave
await aaveConnector.borrowFromAave(
    USDC_ADDRESS,
    parseUnits('50000000', 6),
    2  // Variable rate (cheaper for short-term)
);

// Step 2: AaveConnector transfers $50M USDC to LiquidityHub
// Hub can now allocate to CelticSpoke, FTHSpoke, etc.

// Step 3: Repay when Spokes return credit
await aaveConnector.repayToAave(
    USDC_ADDRESS,
    parseUnits('50000000', 6),
    2  // Variable rate
);
```

**Benefits:**
- Access Aave's $15B+ liquidity
- Borrow at competitive rates (2-5% APY)
- No need to bootstrap liquidity from scratch

---

#### **3. Flash Loans from Aave (Arbitrage)**

```solidity
function flashLoan(
    address[] calldata assets,
    uint256[] calldata amounts,
    uint256[] calldata modes,
    address onBehalfOf,
    bytes calldata params,
    uint16 referralCode
) external onlyRole(OPERATOR_ROLE)
```

**Example: Arbitrage opportunity on Unykorn L1**

```typescript
// Step 1: Detect price discrepancy
// USDC on UnyDeFiSpoke: $1.02 (overpriced)
// USDC on Aave: $1.00 (normal)

// Step 2: Flash loan $10M USDC from Aave
await aaveConnector.flashLoan(
    [USDC_ADDRESS],
    [parseUnits('10000000', 6)],
    [0],  // No debt (flash loan mode)
    aaveConnector.address,
    ethers.utils.defaultAbiCoder.encode(
        ['address', 'uint256'],
        [UNY_DEFI_SPOKE_ADDRESS, parseUnits('10000000', 6)]
    ),
    0  // No referral code
);

// Step 3: AaveConnector.executeOperation() callback
// - Buy $10M USDC on UnyDeFiSpoke at $1.02
// - Sell $10M USDC on Aave at $1.00
// - Profit: $200,000 - flash loan premium (0.09% = $9,000)
// - Net profit: $191,000

// Step 4: Repay flash loan + premium
// Aave Pool automatically pulls repayment
```

**Benefits:**
- Zero capital required (flash loan = instant loan + repayment in 1 tx)
- Aave's flash loan premium: 0.09% ($9,000 per $10M)
- Profit goes to LiquidityHub treasury → distributed to liquidity providers

---

## 📊 Use Case Matrix

| Scenario | Hub Action | Aave Action | Result |
|----------|-----------|-------------|---------|
| **Idle Liquidity** | Supply $10M USDC | Receive aUSDC (5% APY) | Hub earns yield |
| **Credit Demand Spike** | Borrow $50M USDC | Charge 3% APY | Hub pays interest |
| **Arbitrage Opportunity** | Flash loan $10M USDC | Charge 0.09% premium | Hub profits $191k |
| **Institutional Client** | Delegate credit | Client borrows directly | Hub earns spread |

---

## 🔐 Security Model

### **1. Role-Based Access Control**

```solidity
bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");

modifier onlyRole(bytes32 role) {
    require(hasRole(role, msg.sender), "AaveConnector: unauthorized");
    _;
}
```

**Who Can Execute:**
- ✅ **OPERATOR_ROLE**: LiquidityHub admin, Unykorn DAO multisig
- ❌ **No one else**: Even LiquidityHub itself cannot call directly (must grant OPERATOR_ROLE)

---

### **2. Flash Loan Callback Verification**

```solidity
function executeOperation(
    address[] calldata assets,
    uint256[] calldata amounts,
    uint256[] calldata premiums,
    address initiator,
    bytes calldata params
) external returns (bool) {
    require(msg.sender == aavePool, "AaveConnector: unauthorized caller");
    require(initiator == address(this), "AaveConnector: unauthorized initiator");
    
    // Execute flash loan logic
    // ...
    
    return true;
}
```

**Security Checks:**
- ✅ `msg.sender == aavePool`: Only Aave Pool can call
- ✅ `initiator == address(this)`: Only AaveConnector can initiate

---

### **3. ReentrancyGuard**

```solidity
contract AaveConnector is 
    UUPSUpgradeable, 
    AccessControlUpgradeable, 
    ReentrancyGuardUpgradeable 
{
    function supplyToAave(...) external nonReentrant { }
    function borrowFromAave(...) external nonReentrant { }
}
```

**Protection Against:**
- ❌ Flash loan reentrancy attacks
- ❌ Double-spend vulnerabilities
- ❌ State manipulation attacks

---

## 🧪 Deployment Guide

### **Step 1: Deploy AaveConnector**

```bash
forge script scripts/deployAaveConnector.s.sol \
  --rpc-url https://rpc.unykorn.org \
  --broadcast \
  --verify
```

**Constructor Parameters:**
- `_admin`: Unykorn DAO multisig (0x...)
- `_aavePool`: Aave v3 Pool address (varies by chain)
  - Ethereum: `0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2`
  - Polygon: `0x794a61358D6845594F94dc1DB02A252b5b4814aD`
  - Avalanche: `0x794a61358D6845594F94dc1DB02A252b5b4814aD`
- `_aaveDataProvider`: Aave PoolDataProvider address
- `_liquidityHub`: LiquidityHub contract address

---

### **Step 2: Grant OPERATOR_ROLE**

```bash
cast send $AAVE_CONNECTOR \
  "grantRole(bytes32,address)" \
  $(cast keccak "OPERATOR_ROLE") \
  $LIQUIDITY_HUB_ADMIN
```

---

### **Step 3: Approve AaveConnector in LiquidityHub**

```solidity
// LiquidityHub must approve AaveConnector to pull funds
await liquidityHub.grantRole(SPOKE_ROLE, aaveConnector.address);
```

---

### **Step 4: Test Supply to Aave**

```typescript
// Supply $1M USDC to Aave
await aaveConnector.supplyToAave(
    USDC_ADDRESS,
    parseUnits('1000000', 6)
);

// Check aUSDC balance
const aUSDC = await aaveConnector.getATokenBalance(USDC_ADDRESS);
console.log('aUSDC balance:', ethers.formatUnits(aUSDC, 6));
// Expected: ~1,000,000 aUSDC (grows over time with yield)
```

---

### **Step 5: Test Borrow from Aave**

```typescript
// Borrow $500k USDC from Aave
await aaveConnector.borrowFromAave(
    USDC_ADDRESS,
    parseUnits('500000', 6),
    2  // Variable rate
);

// Check debt balance
const debt = await aaveConnector.getDebtBalance(USDC_ADDRESS);
console.log('Debt balance:', ethers.formatUnits(debt, 6));
// Expected: ~500,000 USDC (grows over time with interest)
```

---

## 📈 Performance Metrics

### **Aave v3 Liquidity (as of Q4 2024)**

| Asset | Total Liquidity | Borrow APY | Supply APY |
|-------|----------------|------------|------------|
| **USDC** | $4.2B | 3.2% | 2.8% |
| **USDT** | $2.8B | 3.5% | 3.1% |
| **DAI** | $1.1B | 4.1% | 3.7% |
| **WETH** | $3.5B | 2.1% | 1.8% |
| **WBTC** | $890M | 1.9% | 1.5% |

**Unykorn Advantage:**
- Access $12B+ Aave liquidity without bootstrapping
- Earn yield on idle Hub reserves (2-4% APY)
- Borrow at competitive rates (2-5% APY)
- Flash loans for arbitrage (0.09% fee)

---

## 🚀 Advanced Strategies

### **Strategy 1: Yield Farming**

```typescript
// Hub has $50M USDC idle
// 1. Supply $50M to Aave → Earn 2.8% APY
// 2. Hub pays Spoke suppliers 2.0% APY
// 3. Hub keeps 0.8% spread = $400k/year profit
```

---

### **Strategy 2: Liquidity Arbitrage**

```typescript
// Detect rate discrepancy
// Aave borrow rate: 3.2%
// Unykorn Spoke borrow rate: 4.5%

// 1. Borrow $10M from Aave at 3.2%
// 2. Lend to Unykorn Spokes at 4.5%
// 3. Net spread: 1.3% = $130k/year profit
```

---

### **Strategy 3: Flash Loan Arbitrage**

```typescript
// Detect price inefficiency
// USDC on UnyDeFiSpoke: $1.02
// USDC on Aave: $1.00

// 1. Flash loan $10M USDC from Aave (0.09% fee)
// 2. Buy USDC on UnyDeFiSpoke at $1.02
// 3. Sell USDC back to Aave at $1.00
// 4. Profit: $200k - $9k = $191k per transaction
```

---

## 🧠 Key Innovations

### **1. Aave as Liquidity Satellite**
- Unykorn L1 = Central gravity well
- Aave = External liquidity source
- No competition, just integration

### **2. Hub-Spoke Credit Delegation**
- Hub borrows from Aave
- Spokes borrow from Hub
- Institutional clients borrow from Spokes
- **3-layer liquidity cascade**

### **3. Flash Loan Composability**
- Aave flash loan → Unykorn arbitrage → Aave repayment
- Single-transaction profit loops
- Capital-efficient (zero collateral required)

---

## 📚 References

- **Aave v3 Documentation**: https://docs.aave.com/developers/
- **Aave v3 Pool Contract**: https://etherscan.io/address/0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2
- **Aave Flash Loans**: https://docs.aave.com/developers/guides/flash-loans
- **Unykorn ULHS Architecture**: `docs/ARCHITECTURE.md`
- **Dual-Mode System**: `docs/DUAL_MODE.md`

---

**STATUS:** ✅ AaveConnector COMPLETE and ready for deployment

**NEXT:** Deploy to Unykorn L1 and connect to LiquidityHub
