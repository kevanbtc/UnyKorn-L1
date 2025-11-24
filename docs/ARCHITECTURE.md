# 🏛️ Unykorn RWA Protocol - Architecture Overview

## 📋 Table of Contents

1. [System Overview](#system-overview)
2. [Core Contracts](#core-contracts)
3. [Contract Interactions](#contract-interactions)
4. [Security Model](#security-model)
5. [Upgrade Strategy](#upgrade-strategy)
6. [Gas Optimization](#gas-optimization)

---

## 🎯 System Overview

The Unykorn RWA Protocol is a **sovereign blockchain infrastructure** for tokenizing real-world assets (RWA) with built-in regulatory compliance, overcollateralized lending, and fractionalized security tokens.

### Design Principles

- **Compliance-First**: All transfers enforce KYC/AML checks via `ComplianceRegistry`
- **Immutable Proof**: VaultProofNFTs contain cryptographic Proof-of-Funds (PoF) hashes
- **Overcollateralized**: Minimum 120% collateral ratio for stablecoin issuance
- **Modular**: Contracts are loosely coupled via `SystemConfig` registry
- **Auditable**: All critical operations emit events for off-chain tracking

### Technology Stack

- **Blockchain**: Unykorn L1 (Hyperledger Besu 24.x, QBFT consensus)
- **Chain ID**: 1337
- **Block Time**: 15 seconds
- **Solidity**: ^0.8.20
- **Libraries**: OpenZeppelin v5.0.1
- **Standards**: ERC-721, ERC-20, ERC-1400 (partial), ERC-6551 (compatible)

---

## 🧩 Core Contracts

### 1. UnykornRWABase.sol (Foundation Library)

**Location**: `contracts/lib/UnykornRWABase.sol`  
**Lines**: 416  
**Purpose**: Constitutional layer providing shared types, errors, and roles

#### Key Components

```solidity
// Roles
bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
bytes32 public constant NOTARY_ROLE = keccak256("NOTARY_ROLE");
bytes32 public constant ORACLE_ROLE = keccak256("ORACLE_ROLE");
bytes32 public constant LIQUIDATOR_ROLE = keccak256("LIQUIDATOR_ROLE");

// Asset Types
enum AssetType { GOLD, SILVER, REAL_ESTATE, BONDS, STOCKS }

// System States
enum ProtocolState { SETUP, ACTIVE, PAUSED, EMERGENCY }
```

#### Design Decisions

- **Why a separate library?** Avoids code duplication, ensures consistency across contracts
- **Why enums over strings?** Gas efficiency (bytes32 vs string storage)
- **Why custom errors?** Cheaper than require strings (EIP-3668)

---

### 2. VaultProofNFT.sol (Asset Anchor)

**Location**: `contracts/VaultProofNFT.sol`  
**Lines**: 624  
**Standard**: ERC-721 + custom extensions  
**Purpose**: Immutable NFT representing RWA custody with Proof-of-Funds

#### Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                      VaultProofNFT                          │
│  ┌────────────┐  ┌────────────┐  ┌──────────────────────┐  │
│  │ ERC-721    │  │ Compliance │  │ Lock/Unlock Mechanics│  │
│  │ Core       │  │ Hooks      │  │ (Collateral)         │  │
│  └────────────┘  └────────────┘  └──────────────────────┘  │
│  ┌────────────────────────────────────────────────────────┐ │
│  │      Metadata: AssetType + Quantity + IPFS URI        │ │
│  │      Proof-of-Funds: Hash + Timestamp + Notary        │ │
│  └────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

#### Key Features

- **Immutable Metadata**: Asset type, quantity, IPFS URI stored on-chain
- **Proof-of-Funds (PoF)**: Notary-signed hash proving physical custody
- **Lock/Unlock**: Collateral manager can lock NFT, preventing transfers
- **Compliance Enforcement**: Pre-transfer hook checks `ComplianceRegistry`

#### Storage Layout

```solidity
struct VaultMetadata {
    bytes32 assetType;        // GOLD, SILVER, etc.
    uint256 quantity;         // Asset quantity (e.g., 100e18 for 100 units)
    string metadataURI;       // IPFS link to off-chain data
    bytes32 pofHash;          // Proof-of-Funds hash
    uint256 pofTimestamp;     // When PoF was attached
    address notary;           // Who signed the PoF
}

mapping(uint256 => VaultMetadata) private _vaultMetadata;
mapping(uint256 => bool) private _lockedAssets;
```

---

### 3. ComplianceRegistry.sol (KYC/AML Engine)

**Location**: `contracts/ComplianceRegistry.sol`  
**Lines**: 720  
**Purpose**: Sovereign regulatory compliance and sanctions enforcement

#### Architecture

```
┌─────────────────────────────────────────────────────────┐
│              ComplianceRegistry                         │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │ Wallet       │  │ Jurisdiction │  │ Sanctions    │  │
│  │ Registry     │  │ Rules        │  │ Lists        │  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
│  ┌─────────────────────────────────────────────────────┐│
│  │         Transfer Validation + Travel Rule          ││
│  └─────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────┘
```

#### Compliance Checks

1. **KYC Verification**: Wallet must have valid KYC hash
2. **Jurisdiction Whitelist**: Country code must be allowed
3. **Sanctions Check**: Wallet not on OFAC/UN sanctions list
4. **Freeze Status**: Wallet not frozen by admin
5. **Daily Limits**: Transfer amount < daily cap (configurable)
6. **Travel Rule**: Metadata required for transfers > $1,000

#### Storage Layout

```solidity
struct WalletInfo {
    bytes32 kycHash;          // Hash of off-chain KYC data
    uint256 jurisdiction;     // Country code (1 = US, 2 = UK, etc.)
    bool isActive;            // Can transact
    bool isFrozen;            // Temporarily disabled
    uint256 dailyLimit;       // Max transfer per 24h
    uint256 lastTransferTime; // For rate limiting
}

mapping(address => WalletInfo) private _wallets;
mapping(bytes32 => bool) private _sanctionsList;
```

---

### 4. CollateralManager.sol (Vault Engine)

**Location**: `contracts/CollateralManager.sol`  
**Lines**: 1,012  
**Purpose**: Core vault logic for RWA collateral management and stablecoin issuance

#### Financial Parameters

```solidity
uint256 public constant MIN_COLLATERAL_RATIO = 12000; // 120% (in basis points)
uint256 public constant MAX_BORROW_RATIO = 8000;     // 80% LTV
uint256 public constant LIQUIDATION_THRESHOLD = 11500; // 115%
uint256 public constant LIQUIDATION_PENALTY = 1000;   // 10%
uint256 public constant GRACE_PERIOD = 24 hours;      // Before liquidation
```

#### Vault Lifecycle

```
1. LOCK COLLATERAL
   ↓
   User locks VaultProofNFT → Valuation stored
   
2. BORROW STABLECOIN
   ↓
   Mint UnyUSD up to 80% of collateral value
   
3. MONITOR HEALTH
   ↓
   Health Factor = Collateral Value / Debt
   
4A. REPAY LOAN              4B. LIQUIDATION
    ↓                           ↓
    Burn UnyUSD                 Health < 115%
    ↓                           ↓
    Unlock collateral           24h grace period
                                ↓
                                Liquidator repays debt
                                ↓
                                NFT transferred to liquidator
                                10% penalty paid to treasury
```

#### Storage Layout

```solidity
struct VaultPosition {
    address owner;            // Borrower
    uint256 collateralValue;  // USD value of NFT
    uint256 debtAmount;       // UnyUSD borrowed
    uint256 lastUpdateTime;   // Last interaction
    bool isActive;            // Vault open
}

mapping(uint256 => VaultPosition) private _vaults; // tokenId => position
```

---

### 5. UnyUSDStablecoin.sol (Stablecoin)

**Location**: `contracts/UnyUSDStablecoin.sol`  
**Lines**: 542  
**Standard**: ERC-20 + compliance hooks  
**Purpose**: Overcollateralized stablecoin backed by RWA

#### Key Features

- **Compliance-Gated Transfers**: Every transfer checks `ComplianceRegistry`
- **Travel Rule Support**: Metadata for transfers > $1,000
- **Minting Authority**: Only `CollateralManager` can mint
- **Supply Cap**: $100M total supply (configurable)
- **Daily Mint Limits**: $1M per day (anti-manipulation)
- **Transfer Fees**: 0% default (admin-adjustable)

#### Storage Layout

```solidity
uint256 public supplyCap;        // $100M
uint256 public dailyMintLimit;   // $1M
uint256 public transferFeeBPS;   // 0 basis points (0%)
address public treasury;         // Fee recipient

mapping(address => uint256) private _dailyMinted; // Rate limiting
```

---

### 6. FractionalRWA.sol (Security Tokens)

**Location**: `contracts/FractionalRWA.sol`  
**Lines**: 722  
**Standard**: ERC-1400 inspired (partitioned tokens)  
**Purpose**: Fractionalized RWA with investor protection

#### Partitions

```solidity
bytes32 public constant PARTITION_COMMON = keccak256("COMMON");
bytes32 public constant PARTITION_PREFERRED = keccak256("PREFERRED");
bytes32 public constant PARTITION_RESTRICTED = keccak256("RESTRICTED");
```

#### Regulatory Features

- **SEC Reg D 506(c)**: Accredited investors only
- **Rule 144**: 180-day lock-up period
- **Rule 2000**: Max 2,000 shareholders
- **Redemption Rights**: Issuer can buy back shares
- **Partition Transfers**: Move shares between security classes

#### Storage Layout

```solidity
struct InvestorInfo {
    bool isAccredited;        // Reg D requirement
    uint256 lockupEnd;        // Rule 144 lock-up
    uint256 totalShares;      // Across all partitions
}

mapping(address => mapping(bytes32 => uint256)) private _balancesByPartition;
mapping(address => InvestorInfo) private _investors;
```

---

### 7. SystemConfig.sol (Protocol Registry)

**Location**: `contracts/SystemConfig.sol`  
**Lines**: 628  
**Purpose**: Central registry binding all RWA protocol modules

#### Architecture

```
┌─────────────────────────────────────────────────────────┐
│                   SystemConfig                          │
│  ┌──────────────────────────────────────────────────┐   │
│  │      Contract Registry (name => address)        │   │
│  │  ┌────────────┐  ┌────────────┐  ┌───────────┐  │   │
│  │  │ COMPLIANCE │  │ VAULT_NFT  │  │ STABLECOIN│  │   │
│  │  │ COLLATERAL │  │ FRACTIONAL │  │ ORACLE    │  │   │
│  │  └────────────┘  └────────────┘  └───────────┘  │   │
│  └──────────────────────────────────────────────────┘   │
│  ┌──────────────────────────────────────────────────┐   │
│  │       Protocol Lifecycle Management              │   │
│  │   SETUP → ACTIVE → PAUSED → EMERGENCY            │   │
│  └──────────────────────────────────────────────────┘   │
│  ┌──────────────────────────────────────────────────┐   │
│  │    Parameter Store (global protocol config)     │   │
│  └──────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────┘
```

#### Key Functions

```solidity
function registerContract(bytes32 name, address contractAddr) external onlyAdmin;
function getContract(bytes32 name) external view returns (address);
function activateProtocol() external onlyAdmin;
function pauseProtocol() external onlyAdmin;
function setParameter(bytes32 key, uint256 value) external onlyAdmin;
```

---

## 🔄 Contract Interactions

### Mint → Lock → Borrow Flow

```
┌──────────┐      1. mintVaultProof()      ┌──────────────┐
│  Admin   │────────────────────────────────>│ VaultProofNFT│
└──────────┘                                 └──────────────┘
                                                      │
                                                      │ NFT minted
                                                      ↓
┌──────────┐      2. approve()             ┌──────────────┐
│ Borrower │────────────────────────────────>│ VaultProofNFT│
└──────────┘                                 └──────────────┘
      │
      │ 3. lockCollateral(tokenId, value)
      ↓
┌───────────────────┐     4. lockAsCollateral()    ┌──────────────┐
│ CollateralManager │───────────────────────────────>│ VaultProofNFT│
└───────────────────┘                                └──────────────┘
      │
      │ 5. borrow(tokenId, amount)
      ↓
┌───────────────────┐     6. mint(borrower, amount) ┌──────────────┐
│ CollateralManager │───────────────────────────────>│ UnyUSD       │
└───────────────────┘                                └──────────────┘
```

### Compliance Check Flow

```
Every transfer triggers:

┌──────────────┐    1. transfer()    ┌──────────────┐
│ VaultProofNFT├─────────────────────>│ _beforeTokenTransfer() hook
│ UnyUSD       │                      └──────────────┘
│ FractionalRWA│                               │
└──────────────┘                               │ 2. canTransfer(from, to, amount)
                                               ↓
                                      ┌──────────────────┐
                                      │ ComplianceRegistry│
                                      └──────────────────┘
                                               │
                                               │ 3. Check:
                                               │    - KYC status
                                               │    - Jurisdiction
                                               │    - Sanctions
                                               │    - Freeze
                                               │    - Daily limits
                                               ↓
                                      ✅ PASS or ❌ REVERT
```

---

## 🛡️ Security Model

### Access Control

- **Role-Based Access Control (RBAC)**: OpenZeppelin `AccessControl`
- **Multi-Sig Required**: Production admin operations require multi-sig
- **Timelock Delays**: 48h delay for critical parameter changes

### Attack Mitigation

| Attack Vector | Mitigation |
|---------------|------------|
| Reentrancy | OpenZeppelin `ReentrancyGuard` on state-changing functions |
| Oracle Manipulation | Multiple price feeds + median calculation + staleness checks |
| Flash Loan Attacks | Collateral lock period prevents instant unlock |
| Front-Running | Commit-reveal scheme for high-value operations |
| Sanctions Evasion | ComplianceRegistry checks on every transfer |
| Liquidation Bot Spam | 24h grace period + liquidation fee |

### Audit Status

- **Status**: Pending external audit
- **Target Auditors**: CertiK, OpenZeppelin, Quantstamp
- **Bug Bounty**: $100k pool for critical vulnerabilities

---

## 🔄 Upgrade Strategy

### Current State: Non-Upgradeable

Contracts are **immutably deployed** for maximum trust and transparency.

### Future: Proxy Pattern (if needed)

```
┌──────────────┐       ┌──────────────┐       ┌──────────────┐
│ Transparent  │ ----→ │ Implementation│       │ Storage      │
│ Proxy        │       │ Contract      │ ----→ │ Layout       │
└──────────────┘       └──────────────┘       └──────────────┘
     ↑                          ↑
     │                          │
     └─────── Timelock ─────────┘
            (48h delay)
```

**Why not upgradeable now?**
- Immutability = trust
- Simpler security model
- No proxy risks (storage collisions, delegate call bugs)

**When to upgrade?**
- Critical bug discovered
- Regulatory requirement changes
- New features required by governance vote

---

## ⚡ Gas Optimization

### Current Optimizations

1. **Custom Errors**: 50% cheaper than `require` strings
2. **Packed Storage**: Struct members aligned to 256-bit slots
3. **Immutable Variables**: `immutable` for deploy-time constants
4. **Batch Operations**: `multicall` support for repeated actions
5. **Event Indexing**: `indexed` parameters for cheaper off-chain queries

### Gas Benchmarks (Unykorn L1)

| Operation | Gas Used | Cost @ 1 Gwei |
|-----------|----------|---------------|
| Mint VaultProofNFT | ~250k | $0.00025 |
| Lock Collateral | ~80k | $0.00008 |
| Borrow Stablecoin | ~150k | $0.00015 |
| Transfer UnyUSD | ~65k | $0.000065 |
| Issue FractionalRWA | ~200k | $0.0002 |
| **Full Lifecycle** | ~745k | **$0.000745** |

**Comparison**: Ethereum mainnet @ 30 Gwei = **$0.02235** for same flow (30x more expensive)

---

## 📊 Deployment Architecture

```
Deployment Order (required for constructor dependencies):

1. SystemConfig            (standalone)
2. ComplianceRegistry      (standalone)
3. VaultProofNFT           (requires ComplianceRegistry)
4. UnyUSDStablecoin        (requires ComplianceRegistry)
5. CollateralManager       (requires VaultNFT, Compliance, Stablecoin)
6. FractionalRWA           (requires ComplianceRegistry)
7. Wire SystemConfig       (register all contracts)
8. Activate Protocol       (SystemConfig.activateProtocol())
```

---

## 🔗 External Dependencies

- **OpenZeppelin v5.0.1**: `AccessControl`, `ERC721`, `ERC20`, `ReentrancyGuard`
- **Chainlink Oracles** (future): Price feeds for gold, silver, real estate
- **IPFS**: Off-chain metadata storage
- **Unykorn L1 RPC**: `https://rpc.unykorn.org`
- **Unykorn Explorer**: `https://scan.unykorn.org`

---

## 📚 Further Reading

- [RWA Flow Diagram](RWA_FLOW.md)
- [SystemConfig Mapping](SYSTEMCONFIG_MAPPING.md)
- [Deployment Plan](DEPLOYMENT_PLAN.md)
- [Storage Layout](STORAGE_LAYOUT.md)
- [README](../README.md)

---

**Built with ❤️ by the Unykorn Protocol Team**
