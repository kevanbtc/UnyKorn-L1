# ULHS Modules and Registries

## Architecture Deep Dive

**Version:** 1.0.0  
**Last Updated:** 2025

---

## Table of Contents

1. [Registry Architecture](#registry-architecture)
2. [Asset Registry](#asset-registry)
3. [Compliance Registry](#compliance-registry)
4. [Proof-of-Funds Registry](#proof-of-funds-registry)
5. [Hub Registry](#hub-registry)
6. [Inter-Registry Communication](#inter-registry-communication)

---

## Registry Architecture

### Design Principles

ULHS uses a **registry-based architecture** to achieve:

1. **Separation of Concerns**: Each registry handles one domain
2. **Upgradeable Data**: Registries are UUPS upgradeable
3. **Access Control**: Role-based permissions via AccessControl
4. **Event-Driven**: All state changes emit events for indexing
5. **Gas Efficiency**: Optimized storage patterns

### Registry Pattern

```
┌──────────────────────────────────────────────────────────┐
│                     ULHS Protocol                         │
├──────────────────────────────────────────────────────────┤
│                                                           │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐      │
│  │   Asset     │  │ Compliance  │  │     PoF     │      │
│  │  Registry   │  │  Registry   │  │  Registry   │      │
│  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘      │
│         │                 │                 │             │
│         └─────────────────┼─────────────────┘             │
│                           │                               │
│                    ┌──────▼──────┐                        │
│                    │     Hub     │                        │
│                    │  Registry   │                        │
│                    └──────┬──────┘                        │
│                           │                               │
│          ┌────────────────┼────────────────┐              │
│          │                │                │              │
│   ┌──────▼──────┐  ┌──────▼──────┐  ┌──────▼──────┐     │
│   │ Liquidity   │  │ Liquidity   │  │   Spoke     │     │
│   │Hub (PERM)   │  │Hub (PERMLESS)│  │   Base      │     │
│   └─────────────┘  └─────────────┘  └─────────────┘     │
│                                                           │
└──────────────────────────────────────────────────────────┘
```

---

## Asset Registry

### Purpose

Maintains the canonical list of supported assets and their configurations.

### Core Data Structure

```solidity
struct AssetConfig {
    address asset;              // ERC20 token address
    bool isSupported;          // Asset enabled for ULHS
    uint256 collateralFactor;  // Basis points (e.g., 7500 = 75%)
    uint256 liquidationThreshold; // Basis points
    uint256 liquidationBonus;  // Basis points
    uint256 supplyCap;         // Max supply allowed (0 = unlimited)
    uint256 borrowCap;         // Max borrow allowed (0 = unlimited)
    uint256 reserveFactor;     // Protocol revenue share (basis points)
    bool canBorrow;            // Borrowing enabled
    bool canCollateralize;     // Can be used as collateral
    address priceOracle;       // Chainlink oracle address
}
```

### Key Functions

#### Register Asset

```solidity
function registerAsset(
    address asset,
    uint256 collateralFactor,
    uint256 liquidationThreshold,
    uint256 liquidationBonus,
    address priceOracle
) external onlyRole(ASSET_MANAGER_ROLE)
```

**Usage:**
```typescript
await assetRegistry.registerAsset(
    USDC_ADDRESS,
    7500, // 75% collateral factor
    8000, // 80% liquidation threshold
    500,  // 5% liquidation bonus
    USDC_ORACLE_ADDRESS
);
```

#### Update Asset Configuration

```solidity
function updateAssetConfig(
    address asset,
    uint256 collateralFactor,
    uint256 liquidationThreshold,
    uint256 supplyCap,
    uint256 borrowCap
) external onlyRole(ASSET_MANAGER_ROLE)
```

#### Query Asset Data

```solidity
function getAssetConfig(address asset) 
    external view returns (AssetConfig memory)
```

### Risk Parameters

| Parameter | Description | Typical Range |
|-----------|-------------|---------------|
| **Collateral Factor** | % of value that can be borrowed against | 60-80% |
| **Liquidation Threshold** | % at which liquidation starts | 75-85% |
| **Liquidation Bonus** | Incentive for liquidators | 5-15% |
| **Reserve Factor** | Protocol fee on interest | 10-20% |

**Example: USDC Configuration**

```json
{
  "asset": "0x...",
  "collateralFactor": 7500,    // 75%
  "liquidationThreshold": 8000, // 80%
  "liquidationBonus": 500,      // 5%
  "reserveFactor": 1000,        // 10%
  "supplyCap": 10000000e6,      // 10M USDC
  "borrowCap": 8000000e6,       // 8M USDC
  "canBorrow": true,
  "canCollateralize": true
}
```

---

## Compliance Registry

### Purpose

Enforces regulatory compliance rules for PERMISSIONED mode operations.

### Core Data Structure

```solidity
struct ComplianceRule {
    uint256 ruleId;
    string ruleName;
    RuleType ruleType;
    bool isActive;
    bytes ruleData;
}

enum RuleType {
    KYC_REQUIRED,
    ACCREDITED_INVESTOR_ONLY,
    JURISDICTION_WHITELIST,
    JURISDICTION_BLACKLIST,
    TRANSACTION_LIMIT,
    HOLDING_PERIOD
}

struct UserCompliance {
    address user;
    bool kycVerified;
    bool accreditedInvestor;
    string jurisdiction;
    uint256 verifiedAt;
    uint256 expiresAt;
    address verifier;
}
```

### Key Functions

#### Register Compliance Rule

```solidity
function registerRule(
    string calldata ruleName,
    RuleType ruleType,
    bytes calldata ruleData
) external onlyRole(COMPLIANCE_ADMIN_ROLE)
```

**Usage:**
```typescript
// KYC Required Rule
await complianceRegistry.registerRule(
    "US KYC Requirement",
    RuleType.KYC_REQUIRED,
    "0x" // No additional data needed
);

// Jurisdiction Whitelist
const whitelist = ethers.utils.defaultAbiCoder.encode(
    ["string[]"],
    [["US", "UK", "SG", "CH"]]
);
await complianceRegistry.registerRule(
    "Approved Jurisdictions",
    RuleType.JURISDICTION_WHITELIST,
    whitelist
);
```

#### Verify User Compliance

```solidity
function verifyUser(
    address user,
    bool kycVerified,
    bool accreditedInvestor,
    string calldata jurisdiction,
    uint256 expiresAt
) external onlyRole(COMPLIANCE_VERIFIER_ROLE)
```

#### Check Compliance

```solidity
function isCompliant(address user, uint256 ruleId) 
    external view returns (bool)
```

### Compliance Workflows

#### PERMISSIONED Mode: User Onboarding

```mermaid
sequenceDiagram
    User->>KYC Provider: Submit KYC documents
    KYC Provider->>ComplianceRegistry: verifyUser()
    ComplianceRegistry->>User: Compliance status updated
    User->>LiquidityHub: supply() / borrow()
    LiquidityHub->>ComplianceRegistry: isCompliant()?
    ComplianceRegistry-->>LiquidityHub: true ✓
    LiquidityHub->>User: Transaction approved
```

#### PERMISSIONLESS Mode: No Compliance Checks

```mermaid
sequenceDiagram
    User->>LiquidityHub: supply() / borrow()
    Note over LiquidityHub: No compliance check
    LiquidityHub->>User: Transaction approved
```

---

## Proof-of-Funds Registry

### Purpose

Manages attestations proving users have real-world assets backing their ULHS positions.

### Core Data Structure

```solidity
struct Attestation {
    string attestationId;
    address attester;
    address subject;
    address asset;
    uint256 amount;
    uint256 timestamp;
    uint256 expiresAt;
    bool isValid;
    AttestationType attestationType;
}

enum AttestationType {
    BANK_STATEMENT,
    CUSTODIAN_REPORT,
    ORACLE_VERIFICATION,
    AUDITOR_CERTIFICATION
}

struct AttesterProfile {
    address attester;
    string name;
    bool isApproved;
    uint256 totalAttestations;
    uint256 validAttestations;
    uint256 revokedAttestations;
    uint256 reputation; // Basis points
}
```

### Key Functions

#### Submit Attestation

```solidity
function submitAttestation(
    string calldata attestationId,
    address subject,
    address asset,
    uint256 amount,
    uint256 expiresAt,
    AttestationType attestationType,
    bytes calldata signature
) external onlyRole(ATTESTER_ROLE)
```

**Usage:**
```typescript
await pofRegistry.submitAttestation(
    "POF-2025-001-USDC",
    USER_ADDRESS,
    USDC_ADDRESS,
    1000000e6, // 1M USDC
    Math.floor(Date.now() / 1000) + 30 * 86400, // 30 days
    AttestationType.BANK_STATEMENT,
    SIGNATURE
);
```

#### Verify Attestation

```solidity
function verifyAttestation(string calldata attestationId) 
    external view returns (bool)
```

#### Get Backing Ratio

```solidity
function getBackingRatio(address asset) 
    external view returns (
        uint256 totalClaims,
        uint256 totalProofs,
        uint256 ratio,
        bool isFullyBacked
    )
```

### Attestation Lifecycle

```
1. SUBMIT → 2. ACTIVE → 3. EXPIRE/REVOKE
    │           │             │
    │           │             │
    v           v             v
 Attester   Valid for     No longer
  creates    queries       valid
```

### Reputation System

Attesters earn reputation based on:

```solidity
reputation = (validAttestations / totalAttestations) * 10000
```

- **Excellent**: 9500+ (95%+)
- **Good**: 9000-9499 (90-94.9%)
- **Acceptable**: 8000-8999 (80-89.9%)
- **Poor**: <8000 (<80%)

---

## Hub Registry

### Purpose

Maintains the global registry of all LiquidityHubs and tracks their hierarchical relationships.

### Core Data Structure

```solidity
struct HubMetadata {
    string hubId;
    address hubAddress;
    HubMode mode; // PERMISSIONED or PERMISSIONLESS
    bool isActive;
    uint256 createdAt;
    address admin;
    uint256 totalSpokes;
    string[] spokeIds;
}

enum HubMode {
    PERMISSIONED,
    PERMISSIONLESS
}
```

### Key Functions

#### Register Hub

```solidity
function registerHub(
    string calldata hubId,
    address hubAddress,
    HubMode mode,
    address admin
) external onlyRole(HUB_ADMIN_ROLE)
```

#### Register Spoke

```solidity
function registerSpoke(
    string calldata hubId,
    string calldata spokeId,
    address spokeAddress
) external onlyRole(HUB_ADMIN_ROLE)
```

#### Query Hub Data

```solidity
function getHub(string calldata hubId) 
    external view returns (HubMetadata memory)

function getHubSpokes(string calldata hubId) 
    external view returns (string[] memory)
```

### Hub Hierarchy

```
HubRegistry
    │
    ├─> PERMISSIONED_HUB_001
    │   ├─> PERM_SPOKE_001 (JPMorgan)
    │   ├─> PERM_SPOKE_002 (Goldman Sachs)
    │   └─> PERM_SPOKE_003 (Morgan Stanley)
    │
    └─> PERMISSIONLESS_HUB_001
        ├─> PERMLESS_SPOKE_001
        ├─> PERMLESS_SPOKE_002
        └─> PERMLESS_SPOKE_003
```

---

## Inter-Registry Communication

### Validation Flow Example: Supply Operation

```mermaid
sequenceDiagram
    participant User
    participant Spoke
    participant Hub
    participant AR as AssetRegistry
    participant CR as ComplianceRegistry
    participant PR as PoFRegistry

    User->>Spoke: supply(asset, amount)
    Spoke->>Hub: requestCreditLine()
    Hub->>AR: isAssetSupported(asset)?
    AR-->>Hub: true ✓
    Hub->>CR: isCompliant(user)?
    CR-->>Hub: true ✓
    Hub->>PR: getBackingRatio(asset)?
    PR-->>Hub: 100% ✓
    Hub->>Spoke: creditApproved()
    Spoke->>User: Supply successful
```

### Registry Update Propagation

When an asset is disabled in AssetRegistry:

```
1. AssetRegistry.disableAsset(USDC)
     ↓
2. Event: AssetDisabled(USDC)
     ↓
3. LiquidityHub (listener) → Pause USDC operations
     ↓
4. All Spokes (listeners) → Reject USDC supply/borrow
```

---

## Best Practices

### Registry Management

✅ **DO:**
- Always validate asset existence before operations
- Cache registry lookups when possible
- Subscribe to registry events for state changes
- Use batch queries for multiple assets

❌ **DON'T:**
- Assume assets are always supported
- Ignore compliance failures silently
- Hard-code asset addresses
- Skip PoF validation in PERMISSIONED mode

### Role Management

Each registry uses AccessControl:

```solidity
REGISTRY_ADMIN_ROLE    → Full control
ASSET_MANAGER_ROLE     → AssetRegistry operations
COMPLIANCE_ADMIN_ROLE  → ComplianceRegistry operations
ATTESTER_ROLE          → PoF attestation submission
HUB_ADMIN_ROLE         → HubRegistry operations
```

**Recommended Setup:**
- Admin roles → Multisig wallet
- Manager roles → Operational team (time-locked)
- Attester roles → Approved institutions only

---

## Support

- **Technical Docs**: https://docs.unykorn.com/ulhs/registries
- **Integration Help**: integrations@unykorn.com

---

**End of Modules and Registries Documentation**
