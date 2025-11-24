# Gas Optimization Report

**Generated:** 11/24/2025, 7:32:29 AM

**Total Contracts Analyzed:** 7

**Total Potential Savings:** 664,700 gas

---

## Executive Summary

- **High Priority Contracts:** 3 (most frequently used)
- **Medium Priority Contracts:** 2
- **Low Priority Contracts:** 2

| Priority | Contracts | Potential Savings |
|----------|-----------|-------------------|
| 🔴 HIGH | 3 | 200,800 gas |
| 🟡 MEDIUM | 2 | 187,100 gas |
| 🟢 LOW | 2 | 276,800 gas |

---

## Detailed Analysis

### 🔴 HIGH Priority Contracts

#### CollateralManager

- **Lines of Code:** 716
- **Total Potential Savings:** 157,700 gas
- **Opportunities Found:** 14

**Optimization Opportunities:**

- **undefined** (80,000 gas)
  - Storage slot optimization possible in struct LoanPosition
  - Example: `// Instead of:
struct LoanPosition {
  uint256 field1;
  uint256 field2;
}

// Consider:
struct LoanPosition {
  uint96 field1;
  uint96 field2;
  uint64 field3; // All fit in 1 slot
}`

- **undefined** (2,100 gas)
  - Storage variable 'msg' accessed 2 times without caching
  - Example: `// Before:
function lockAndBorrow() {
  require(msg.field > 0);
  msg.field++;
}

// After:
function lockAndBorrow() {
  Type memory cached = msg;
  require(cached.field > 0);
  cached.field++;
  msg = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'position' accessed 2 times without caching
  - Example: `// Before:
function borrow() {
  require(position.field > 0);
  position.field++;
}

// After:
function borrow() {
  Type memory cached = position;
  require(cached.field > 0);
  cached.field++;
  position = cached;
}`

- **undefined** (4,200 gas)
  - Storage variable 'msg' accessed 3 times without caching
  - Example: `// Before:
function borrow() {
  require(msg.field > 0);
  msg.field++;
}

// After:
function borrow() {
  Type memory cached = msg;
  require(cached.field > 0);
  cached.field++;
  msg = cached;
}`

- **undefined** (16,800 gas)
  - Storage variable 'position' accessed 9 times without caching
  - Example: `// Before:
function repay() {
  require(position.field > 0);
  position.field++;
}

// After:
function repay() {
  Type memory cached = position;
  require(cached.field > 0);
  cached.field++;
  position = cached;
}`

- **undefined** (10,500 gas)
  - Storage variable 'position' accessed 6 times without caching
  - Example: `// Before:
function unlock() {
  require(position.field > 0);
  position.field++;
}

// After:
function unlock() {
  Type memory cached = position;
  require(cached.field > 0);
  cached.field++;
  position = cached;
}`

- **undefined** (4,200 gas)
  - Storage variable 'msg' accessed 3 times without caching
  - Example: `// Before:
function unlock() {
  require(msg.field > 0);
  msg.field++;
}

// After:
function unlock() {
  Type memory cached = msg;
  require(cached.field > 0);
  cached.field++;
  msg = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'position' accessed 2 times without caching
  - Example: `// Before:
function liquidate() {
  require(position.field > 0);
  position.field++;
}

// After:
function liquidate() {
  Type memory cached = position;
  require(cached.field > 0);
  cached.field++;
  position = cached;
}`

- **undefined** (6,300 gas)
  - Storage variable 'position' accessed 4 times without caching
  - Example: `// Before:
function _executeLiquidation() {
  require(position.field > 0);
  position.field++;
}

// After:
function _executeLiquidation() {
  Type memory cached = position;
  require(cached.field > 0);
  cached.field++;
  position = cached;
}`

- **undefined** (4,200 gas)
  - Storage variable 'msg' accessed 3 times without caching
  - Example: `// Before:
function _executeLiquidation() {
  require(msg.field > 0);
  msg.field++;
}

// After:
function _executeLiquidation() {
  Type memory cached = msg;
  require(cached.field > 0);
  cached.field++;
  msg = cached;
}`

- **undefined** (6,300 gas)
  - Storage variable 'position' accessed 4 times without caching
  - Example: `// Before:
function batchLiquidate() {
  require(position.field > 0);
  position.field++;
}

// After:
function batchLiquidate() {
  Type memory cached = position;
  require(cached.field > 0);
  cached.field++;
  position = cached;
}`

- **undefined** (6,300 gas)
  - Storage variable 'position' accessed 4 times without caching
  - Example: `// Before:
function updateValuation() {
  require(position.field > 0);
  position.field++;
}

// After:
function updateValuation() {
  Type memory cached = position;
  require(cached.field > 0);
  cached.field++;
  position = cached;
}`

- **undefined** (6,300 gas)
  - Storage variable 'position' accessed 4 times without caching
  - Example: `// Before:
function getCollateralRatio() {
  require(position.field > 0);
  position.field++;
}

// After:
function getCollateralRatio() {
  Type memory cached = position;
  require(cached.field > 0);
  cached.field++;
  position = cached;
}`

- **undefined** (6,300 gas)
  - Storage variable 'position' accessed 4 times without caching
  - Example: `// Before:
function _isUndercollateralized() {
  require(position.field > 0);
  position.field++;
}

// After:
function _isUndercollateralized() {
  Type memory cached = position;
  require(cached.field > 0);
  cached.field++;
  position = cached;
}`

#### FractionalRWA

- **Lines of Code:** 751
- **Total Potential Savings:** 14,700 gas
- **Opportunities Found:** 5

**Optimization Opportunities:**

- **undefined** (2,100 gas)
  - Storage variable 'block' accessed 2 times without caching
  - Example: `// Before:
function updateNAV() {
  require(block.field > 0);
  block.field++;
}

// After:
function updateNAV() {
  Type memory cached = block;
  require(cached.field > 0);
  cached.field++;
  block = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'UnykornValidation' accessed 2 times without caching
  - Example: `// Before:
function mintPartition() {
  require(UnykornValidation.field > 0);
  UnykornValidation.field++;
}

// After:
function mintPartition() {
  Type memory cached = UnykornValidation;
  require(cached.field > 0);
  cached.field++;
  UnykornValidation = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'UnykornValidation' accessed 2 times without caching
  - Example: `// Before:
function burnPartition() {
  require(UnykornValidation.field > 0);
  UnykornValidation.field++;
}

// After:
function burnPartition() {
  Type memory cached = UnykornValidation;
  require(cached.field > 0);
  cached.field++;
  UnykornValidation = cached;
}`

- **undefined** (4,200 gas)
  - Storage variable 'UnykornValidation' accessed 3 times without caching
  - Example: `// Before:
function _transferPartition() {
  require(UnykornValidation.field > 0);
  UnykornValidation.field++;
}

// After:
function _transferPartition() {
  Type memory cached = UnykornValidation;
  require(cached.field > 0);
  cached.field++;
  UnykornValidation = cached;
}`

- **undefined** (4,200 gas)
  - Storage variable 'Partition' accessed 3 times without caching
  - Example: `// Before:
function getAllPartitionBalances() {
  require(Partition.field > 0);
  Partition.field++;
}

// After:
function getAllPartitionBalances() {
  Type memory cached = Partition;
  require(cached.field > 0);
  cached.field++;
  Partition = cached;
}`

#### UnyUSDStablecoin

- **Lines of Code:** 540
- **Total Potential Savings:** 28,400 gas
- **Opportunities Found:** 5

**Optimization Opportunities:**

- **undefined** (20,000 gas)
  - Storage slot optimization possible in struct MintLimit
  - Example: `// Instead of:
struct MintLimit {
  uint256 field1;
  uint256 field2;
}

// Consider:
struct MintLimit {
  uint96 field1;
  uint96 field2;
  uint64 field3; // All fit in 1 slot
}`

- **undefined** (2,100 gas)
  - Storage variable 'UnykornValidation' accessed 2 times without caching
  - Example: `// Before:
function mint() {
  require(UnykornValidation.field > 0);
  UnykornValidation.field++;
}

// After:
function mint() {
  Type memory cached = UnykornValidation;
  require(cached.field > 0);
  cached.field++;
  UnykornValidation = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'msg' accessed 2 times without caching
  - Example: `// Before:
function burn() {
  require(msg.field > 0);
  msg.field++;
}

// After:
function burn() {
  Type memory cached = msg;
  require(cached.field > 0);
  cached.field++;
  msg = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'msg' accessed 2 times without caching
  - Example: `// Before:
function transferWithMetadata() {
  require(msg.field > 0);
  msg.field++;
}

// After:
function transferWithMetadata() {
  Type memory cached = msg;
  require(cached.field > 0);
  cached.field++;
  msg = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'mintLimit' accessed 2 times without caching
  - Example: `// Before:
function getDailyMintLimit() {
  require(mintLimit.field > 0);
  mintLimit.field++;
}

// After:
function getDailyMintLimit() {
  Type memory cached = mintLimit;
  require(cached.field > 0);
  cached.field++;
  mintLimit = cached;
}`

### 🟡 MEDIUM Priority Contracts

#### ComplianceRegistry

- **Lines of Code:** 721
- **Total Potential Savings:** 145,100 gas
- **Opportunities Found:** 19

**Optimization Opportunities:**

- **undefined** (60,000 gas)
  - Storage slot optimization possible in struct JurisdictionRules
  - Example: `// Instead of:
struct JurisdictionRules {
  uint256 field1;
  uint256 field2;
}

// Consider:
struct JurisdictionRules {
  uint96 field1;
  uint96 field2;
  uint64 field3; // All fit in 1 slot
}`

- **undefined** (20,000 gas)
  - Storage slot optimization possible in struct DailyTransferLog
  - Example: `// Instead of:
struct DailyTransferLog {
  uint256 field1;
  uint256 field2;
}

// Consider:
struct DailyTransferLog {
  uint96 field1;
  uint96 field2;
  uint64 field3; // All fit in 1 slot
}`

- **undefined** (12,600 gas)
  - Storage variable 'profile' accessed 7 times without caching
  - Example: `// Before:
function updateProfile() {
  require(profile.field > 0);
  profile.field++;
}

// After:
function updateProfile() {
  Type memory cached = profile;
  require(cached.field > 0);
  cached.field++;
  profile = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'ComplianceStatus' accessed 2 times without caching
  - Example: `// Before:
function updateProfile() {
  require(ComplianceStatus.field > 0);
  ComplianceStatus.field++;
}

// After:
function updateProfile() {
  Type memory cached = ComplianceStatus;
  require(cached.field > 0);
  cached.field++;
  ComplianceStatus = cached;
}`

- **undefined** (4,200 gas)
  - Storage variable 'block' accessed 3 times without caching
  - Example: `// Before:
function updateProfile() {
  require(block.field > 0);
  block.field++;
}

// After:
function updateProfile() {
  Type memory cached = block;
  require(cached.field > 0);
  cached.field++;
  block = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'profile' accessed 2 times without caching
  - Example: `// Before:
function addToSanctionsList() {
  require(profile.field > 0);
  profile.field++;
}

// After:
function addToSanctionsList() {
  Type memory cached = profile;
  require(cached.field > 0);
  cached.field++;
  profile = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'ComplianceStatus' accessed 2 times without caching
  - Example: `// Before:
function addToSanctionsList() {
  require(ComplianceStatus.field > 0);
  ComplianceStatus.field++;
}

// After:
function addToSanctionsList() {
  Type memory cached = ComplianceStatus;
  require(cached.field > 0);
  cached.field++;
  ComplianceStatus = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'profile' accessed 2 times without caching
  - Example: `// Before:
function unfreezeWallet() {
  require(profile.field > 0);
  profile.field++;
}

// After:
function unfreezeWallet() {
  Type memory cached = profile;
  require(cached.field > 0);
  cached.field++;
  profile = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'ComplianceStatus' accessed 2 times without caching
  - Example: `// Before:
function unfreezeWallet() {
  require(ComplianceStatus.field > 0);
  ComplianceStatus.field++;
}

// After:
function unfreezeWallet() {
  Type memory cached = ComplianceStatus;
  require(cached.field > 0);
  cached.field++;
  ComplianceStatus = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'rules' accessed 2 times without caching
  - Example: `// Before:
function setJurisdictionRules() {
  require(rules.field > 0);
  rules.field++;
}

// After:
function setJurisdictionRules() {
  Type memory cached = rules;
  require(cached.field > 0);
  cached.field++;
  rules = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'profile' accessed 2 times without caching
  - Example: `// Before:
function checkCompliance() {
  require(profile.field > 0);
  profile.field++;
}

// After:
function checkCompliance() {
  Type memory cached = profile;
  require(cached.field > 0);
  cached.field++;
  profile = cached;
}`

- **undefined** (8,400 gas)
  - Storage variable 'fromProfile' accessed 5 times without caching
  - Example: `// Before:
function canTransfer() {
  require(fromProfile.field > 0);
  fromProfile.field++;
}

// After:
function canTransfer() {
  Type memory cached = fromProfile;
  require(cached.field > 0);
  cached.field++;
  fromProfile = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'ComplianceStatus' accessed 2 times without caching
  - Example: `// Before:
function canTransfer() {
  require(ComplianceStatus.field > 0);
  ComplianceStatus.field++;
}

// After:
function canTransfer() {
  Type memory cached = ComplianceStatus;
  require(cached.field > 0);
  cached.field++;
  ComplianceStatus = cached;
}`

- **undefined** (8,400 gas)
  - Storage variable 'toProfile' accessed 5 times without caching
  - Example: `// Before:
function canTransfer() {
  require(toProfile.field > 0);
  toProfile.field++;
}

// After:
function canTransfer() {
  Type memory cached = toProfile;
  require(cached.field > 0);
  cached.field++;
  toProfile = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'block' accessed 2 times without caching
  - Example: `// Before:
function canTransfer() {
  require(block.field > 0);
  block.field++;
}

// After:
function canTransfer() {
  Type memory cached = block;
  require(cached.field > 0);
  cached.field++;
  block = cached;
}`

- **undefined** (4,200 gas)
  - Storage variable 'rules' accessed 3 times without caching
  - Example: `// Before:
function checkDailyLimit() {
  require(rules.field > 0);
  rules.field++;
}

// After:
function checkDailyLimit() {
  Type memory cached = rules;
  require(cached.field > 0);
  cached.field++;
  rules = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'log' accessed 2 times without caching
  - Example: `// Before:
function checkDailyLimit() {
  require(log.field > 0);
  log.field++;
}

// After:
function checkDailyLimit() {
  Type memory cached = log;
  require(cached.field > 0);
  cached.field++;
  log = cached;
}`

- **undefined** (4,200 gas)
  - Storage variable 'log' accessed 3 times without caching
  - Example: `// Before:
function recordTransfer() {
  require(log.field > 0);
  log.field++;
}

// After:
function recordTransfer() {
  Type memory cached = log;
  require(cached.field > 0);
  cached.field++;
  log = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'log' accessed 2 times without caching
  - Example: `// Before:
function getDailyTransferVolume() {
  require(log.field > 0);
  log.field++;
}

// After:
function getDailyTransferVolume() {
  Type memory cached = log;
  require(cached.field > 0);
  cached.field++;
  log = cached;
}`

#### VaultProofNFT

- **Lines of Code:** 621
- **Total Potential Savings:** 42,000 gas
- **Opportunities Found:** 6

**Optimization Opportunities:**

- **undefined** (6,300 gas)
  - Storage variable 'UnykornValidation' accessed 4 times without caching
  - Example: `// Before:
function mintVaultProof() {
  require(UnykornValidation.field > 0);
  UnykornValidation.field++;
}

// After:
function mintVaultProof() {
  Type memory cached = UnykornValidation;
  require(cached.field > 0);
  cached.field++;
  UnykornValidation = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'asset' accessed 2 times without caching
  - Example: `// Before:
function mintVaultProof() {
  require(asset.field > 0);
  asset.field++;
}

// After:
function mintVaultProof() {
  Type memory cached = asset;
  require(cached.field > 0);
  cached.field++;
  asset = cached;
}`

- **undefined** (6,300 gas)
  - Storage variable 'proof' accessed 4 times without caching
  - Example: `// Before:
function mintVaultProof() {
  require(proof.field > 0);
  proof.field++;
}

// After:
function mintVaultProof() {
  Type memory cached = proof;
  require(cached.field > 0);
  cached.field++;
  proof = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'msg' accessed 2 times without caching
  - Example: `// Before:
function burnAsset() {
  require(msg.field > 0);
  msg.field++;
}

// After:
function burnAsset() {
  Type memory cached = msg;
  require(cached.field > 0);
  cached.field++;
  msg = cached;
}`

- **undefined** (23,100 gas)
  - Storage variable 'newProof' accessed 12 times without caching
  - Example: `// Before:
function updateProof() {
  require(newProof.field > 0);
  newProof.field++;
}

// After:
function updateProof() {
  Type memory cached = newProof;
  require(cached.field > 0);
  cached.field++;
  newProof = cached;
}`

- **undefined** (2,100 gas)
  - Storage variable 'asset' accessed 2 times without caching
  - Example: `// Before:
function updateProof() {
  require(asset.field > 0);
  asset.field++;
}

// After:
function updateProof() {
  Type memory cached = asset;
  require(cached.field > 0);
  cached.field++;
  asset = cached;
}`

### 🟢 LOW Priority Contracts

#### UnykornRWABase

- **Lines of Code:** 376
- **Total Potential Savings:** 262,100 gas
- **Opportunities Found:** 4

**Optimization Opportunities:**

- **undefined** (120,000 gas)
  - Storage slot optimization possible in struct RWAAsset
  - Example: `// Instead of:
struct RWAAsset {
  uint256 field1;
  uint256 field2;
}

// Consider:
struct RWAAsset {
  uint96 field1;
  uint96 field2;
  uint64 field3; // All fit in 1 slot
}`

- **undefined** (60,000 gas)
  - Storage slot optimization possible in struct ComplianceProfile
  - Example: `// Instead of:
struct ComplianceProfile {
  uint256 field1;
  uint256 field2;
}

// Consider:
struct ComplianceProfile {
  uint96 field1;
  uint96 field2;
  uint64 field3; // All fit in 1 slot
}`

- **undefined** (80,000 gas)
  - Storage slot optimization possible in struct ProofOfFunds
  - Example: `// Instead of:
struct ProofOfFunds {
  uint256 field1;
  uint256 field2;
}

// Consider:
struct ProofOfFunds {
  uint96 field1;
  uint96 field2;
  uint64 field3; // All fit in 1 slot
}`

- **undefined** (2,100 gas)
  - Storage variable 'block' accessed 2 times without caching
  - Example: `// Before:
function requireNotExpired() {
  require(block.field > 0);
  block.field++;
}

// After:
function requireNotExpired() {
  Type memory cached = block;
  require(cached.field > 0);
  cached.field++;
  block = cached;
}`

#### SystemConfig

- **Lines of Code:** 610
- **Total Potential Savings:** 14,700 gas
- **Opportunities Found:** 2

**Optimization Opportunities:**

- **undefined** (8,400 gas)
  - Storage variable 'UnykornValidation' accessed 5 times without caching
  - Example: `// Before:
function registerCoreModules() {
  require(UnykornValidation.field > 0);
  UnykornValidation.field++;
}

// After:
function registerCoreModules() {
  Type memory cached = UnykornValidation;
  require(cached.field > 0);
  cached.field++;
  UnykornValidation = cached;
}`

- **undefined** (6,300 gas)
  - Storage variable 'UnykornValidation' accessed 4 times without caching
  - Example: `// Before:
function registerSupportServices() {
  require(UnykornValidation.field > 0);
  UnykornValidation.field++;
}

// After:
function registerSupportServices() {
  Type memory cached = UnykornValidation;
  require(cached.field > 0);
  cached.field++;
  UnykornValidation = cached;
}`

---

## Implementation Recommendations

### Quick Wins (< 1 hour implementation)

✅ No quick wins identified - all contracts are well-optimized!

### Medium Effort (1-4 hours implementation)

1. **CollateralManager** - undefined
   - Savings: 16,800 gas
   - Storage variable 'position' accessed 9 times without caching

2. **CollateralManager** - undefined
   - Savings: 10,500 gas
   - Storage variable 'position' accessed 6 times without caching

3. **CollateralManager** - undefined
   - Savings: 6,300 gas
   - Storage variable 'position' accessed 4 times without caching

4. **CollateralManager** - undefined
   - Savings: 6,300 gas
   - Storage variable 'position' accessed 4 times without caching

5. **CollateralManager** - undefined
   - Savings: 6,300 gas
   - Storage variable 'position' accessed 4 times without caching

6. **CollateralManager** - undefined
   - Savings: 6,300 gas
   - Storage variable 'position' accessed 4 times without caching

7. **CollateralManager** - undefined
   - Savings: 6,300 gas
   - Storage variable 'position' accessed 4 times without caching

8. **ComplianceRegistry** - undefined
   - Savings: 12,600 gas
   - Storage variable 'profile' accessed 7 times without caching

9. **ComplianceRegistry** - undefined
   - Savings: 8,400 gas
   - Storage variable 'fromProfile' accessed 5 times without caching

10. **ComplianceRegistry** - undefined
   - Savings: 8,400 gas
   - Storage variable 'toProfile' accessed 5 times without caching

11. **SystemConfig** - undefined
   - Savings: 8,400 gas
   - Storage variable 'UnykornValidation' accessed 5 times without caching

12. **SystemConfig** - undefined
   - Savings: 6,300 gas
   - Storage variable 'UnykornValidation' accessed 4 times without caching

13. **VaultProofNFT** - undefined
   - Savings: 6,300 gas
   - Storage variable 'UnykornValidation' accessed 4 times without caching

14. **VaultProofNFT** - undefined
   - Savings: 6,300 gas
   - Storage variable 'proof' accessed 4 times without caching


### Complex Refactors (4+ hours implementation)

1. **CollateralManager** - undefined
   - Savings: 80,000 gas
   - Storage slot optimization possible in struct LoanPosition

2. **ComplianceRegistry** - undefined
   - Savings: 60,000 gas
   - Storage slot optimization possible in struct JurisdictionRules

3. **ComplianceRegistry** - undefined
   - Savings: 20,000 gas
   - Storage slot optimization possible in struct DailyTransferLog

4. **UnykornRWABase** - undefined
   - Savings: 120,000 gas
   - Storage slot optimization possible in struct RWAAsset

5. **UnykornRWABase** - undefined
   - Savings: 60,000 gas
   - Storage slot optimization possible in struct ComplianceProfile

6. **UnykornRWABase** - undefined
   - Savings: 80,000 gas
   - Storage slot optimization possible in struct ProofOfFunds

7. **UnyUSDStablecoin** - undefined
   - Savings: 20,000 gas
   - Storage slot optimization possible in struct MintLimit

8. **VaultProofNFT** - undefined
   - Savings: 23,100 gas
   - Storage variable 'newProof' accessed 12 times without caching

