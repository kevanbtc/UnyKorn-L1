# ULHS Upgrade Guide

## UUPS Proxy Upgrade Procedures

**Version:** 1.0.0  
**Last Updated:** 2025

---

## Table of Contents

1. [Upgrade Architecture](#upgrade-architecture)
2. [Pre-Upgrade Checklist](#pre-upgrade-checklist)
3. [Standard Upgrade Process](#standard-upgrade-process)
4. [Emergency Upgrade Process](#emergency-upgrade-process)
5. [Storage Layout Validation](#storage-layout-validation)
6. [Rollback Procedures](#rollback-procedures)
7. [Testing Requirements](#testing-requirements)

---

## Upgrade Architecture

### UUPS Pattern Overview

ULHS uses the Universal Upgradeable Proxy Standard (UUPS) for all upgradeable contracts:

```
┌─────────────────┐          ┌──────────────────────┐
│  User/Frontend  │          │  UpgradeController   │
└────────┬────────┘          └──────────┬───────────┘
         │                              │
         │                              │ proposeUpgrade()
         │                              │ approveProposal()
         │                              │ executeUpgrade()
         │                              │
         v                              v
┌─────────────────┐          ┌──────────────────────┐
│  Proxy Contract │ -------> │ Implementation Logic │
│  (Storage)      │          │  (LiquidityHub.sol)  │
└─────────────────┘          └──────────────────────┘
```

**Key Principles:**
1. **Proxy holds state** - All storage variables live in the proxy
2. **Implementation holds logic** - Business logic in implementation contract
3. **Upgrade function** - `upgradeToAndCall()` changes implementation pointer
4. **Authorization** - UpgradeController enforces governance and timelocks

### Upgrade Controller Workflow

```
1. PROPOSE → 2. TIMELOCK → 3. APPROVE → 4. EXECUTE
     │            │             │            │
     │            │             │            │
     v            v             v            v
  Submit     Wait 48h      3 Multisig   Call upgrade
  Proposal                 Signatures    Function
```

---

## Pre-Upgrade Checklist

### Code Validation

- [ ] New implementation contract compiled successfully
- [ ] Storage layout validated (no collisions)
- [ ] Foundry tests pass 100%
- [ ] Integration tests pass 100%
- [ ] Security audit completed (for major upgrades)
- [ ] Gas optimization analysis complete

### Storage Layout Validation

```bash
npx hardhat run scripts/validate-storage-layout.ts \
  --old-implementation 0x<OLD_ADDRESS> \
  --new-implementation 0x<NEW_ADDRESS>
```

Expected output:
```
✓ No storage collisions detected
✓ Storage slots aligned correctly
✓ New slots appended (not reordered)
✓ Type hashes match for existing slots
✓ Upgrade is storage-safe
```

### Governance Approval

- [ ] Proposal submitted to UpgradeController
- [ ] Proposal ID recorded: `<PROPOSAL_ID>`
- [ ] Required approvals obtained (3-of-5 multisig)
- [ ] Timelock period elapsed (48 hours)
- [ ] Community notification sent (if PERMISSIONLESS)

### Operational Readiness

- [ ] Backup of current state created
- [ ] Monitoring dashboards ready
- [ ] Alert systems configured
- [ ] Rollback procedure documented
- [ ] Incident response team on standby

---

## Standard Upgrade Process

### Step 1: Deploy New Implementation

```bash
npx hardhat run scripts/deploy-new-implementation.ts \
  --network mainnet \
  --contract LiquidityHub \
  --version 2.0.0
```

**Record:**
- New implementation address: `0x...`
- Transaction hash: `0x...`
- Block number: `<block>`

### Step 2: Register Storage Layout

```bash
npx hardhat run scripts/register-storage-layout.ts \
  --network mainnet \
  --contract 0x<NEW_IMPL_ADDRESS>
```

This registers the new contract's storage layout in StorageValidator.

### Step 3: Propose Upgrade

```bash
npx hardhat run scripts/propose-upgrade.ts \
  --network mainnet \
  --target 0x<PROXY_ADDRESS> \
  --implementation 0x<NEW_IMPL_ADDRESS> \
  --description "Upgrade LiquidityHub to v2.0.0: Add flash loan feature" \
  --emergency false
```

**Output:**
```
✓ Proposal created: ID #42
✓ Timelock: 48 hours (executeAfter: <timestamp>)
✓ Required approvals: 3
✓ Storage validation: PASSED
```

### Step 4: Approve Proposal (Multisig)

Each multisig signer executes:

```bash
npx hardhat run scripts/approve-upgrade.ts \
  --network mainnet \
  --proposal-id 42 \
  --signer <SIGNER_ADDRESS>
```

**Repeat for all signers (minimum 3-of-5).**

### Step 5: Wait for Timelock

Monitor timelock expiration:

```bash
npx hardhat run scripts/check-proposal-status.ts \
  --network mainnet \
  --proposal-id 42
```

**Output:**
```
Proposal #42: Upgrade LiquidityHub to v2.0.0
Status: QUEUED
Approvals: 3/3 ✓
Time remaining: 12h 34m 22s
```

### Step 6: Execute Upgrade

After timelock expires:

```bash
npx hardhat run scripts/execute-upgrade.ts \
  --network mainnet \
  --proposal-id 42
```

**This calls:**
```solidity
UpgradeController.executeUpgrade(proposalId)
  └─> Proxy.upgradeToAndCall(newImplementation, initData)
```

### Step 7: Post-Upgrade Verification

```bash
npx hardhat run scripts/verify-upgrade.ts \
  --network mainnet \
  --proxy 0x<PROXY_ADDRESS>
```

**Checks:**
- [ ] Implementation address updated
- [ ] Storage slots unchanged (existing data intact)
- [ ] New functions callable
- [ ] Old functions still work
- [ ] Events emitted correctly

### Step 8: Integration Tests

```bash
npm run test:integration:mainnet
```

**Test scenarios:**
- All existing functionality works
- New features operational
- No data corruption
- Performance metrics acceptable

---

## Emergency Upgrade Process

### When to Use Emergency Upgrade

- **Critical security vulnerability** discovered
- **Funds at risk** due to contract bug
- **Regulatory compliance** requiring immediate action
- **Approved by emergency admin** with EMERGENCY_ROLE

### Emergency Upgrade Steps

#### 1. Deploy Fix Immediately

```bash
npx hardhat run scripts/deploy-emergency-fix.ts \
  --network mainnet \
  --contract LiquidityHub \
  --version 2.0.1-emergency
```

#### 2. Propose Emergency Upgrade

```bash
npx hardhat run scripts/propose-upgrade.ts \
  --network mainnet \
  --target 0x<PROXY_ADDRESS> \
  --implementation 0x<FIX_ADDRESS> \
  --description "EMERGENCY: Fix critical vulnerability CVE-2025-XXXX" \
  --emergency true
```

**Note:** Emergency flag bypasses timelock.

#### 3. Execute Emergency Upgrade

```bash
npx hardhat run scripts/execute-emergency-upgrade.ts \
  --network mainnet \
  --proposal-id 43 \
  --emergency-admin <EMERGENCY_ADMIN_PRIVATE_KEY>
```

**Requires EMERGENCY_ROLE.**

#### 4. Notify Community

- Post immediate notification to dashboard
- Explain vulnerability (after fix deployed)
- Provide timeline of events
- Schedule post-mortem

---

## Storage Layout Validation

### Why Storage Validation Matters

**CRITICAL:** Incorrect storage layouts can permanently corrupt user data.

**Example of Storage Collision:**

```solidity
// OLD Implementation
contract LiquidityHubV1 {
    uint256 public totalSupply;      // Slot 0
    mapping(address => uint256) balances; // Slot 1
}

// UNSAFE NEW Implementation (BAD)
contract LiquidityHubV2 {
    address public admin;            // Slot 0 (COLLISION!)
    uint256 public totalSupply;      // Slot 1 (moved!)
    mapping(address => uint256) balances; // Slot 2
}
```

**Result:** `admin` overwrites `totalSupply` → **FUNDS LOST**

### Safe Storage Addition

```solidity
// SAFE NEW Implementation
contract LiquidityHubV2 {
    uint256 public totalSupply;      // Slot 0 (unchanged)
    mapping(address => uint256) balances; // Slot 1 (unchanged)
    address public admin;            // Slot 2 (NEW, appended)
}
```

### Using StorageValidator

#### Register Contract Layout

```solidity
// In deployment script
await storageValidator.registerLayout(
    contractAddress,
    slotCount,
    layoutHash
);

// Register each slot
await storageValidator.registerSlot(
    contractAddress,
    slot,
    typeHash,
    varName
);
```

#### Validate Before Upgrade

```solidity
bool safe = await storageValidator.validateUpgrade(
    oldImplementation,
    newImplementation
);

require(safe, "Storage validation failed");
```

#### Generate Safety Report

```bash
npx hardhat run scripts/storage-safety-report.ts \
  --old 0x<OLD_IMPL> \
  --new 0x<NEW_IMPL>
```

**Output:**
```
Storage Safety Report
====================
Old Implementation: 0x1234...
New Implementation: 0x5678...

✓ Storage layout compatible
✓ No collisions detected
✓ 3 new slots added (appended correctly)
✓ All existing slots match type hashes

Warnings: None
Status: SAFE FOR UPGRADE
```

---

## Rollback Procedures

### Scenario 1: Bug Discovered After Upgrade

#### Option A: Upgrade to Previous Version

```bash
npx hardhat run scripts/propose-upgrade.ts \
  --network mainnet \
  --target 0x<PROXY_ADDRESS> \
  --implementation 0x<OLD_IMPL_ADDRESS> \
  --description "Rollback to v1.0.0 due to bug in v2.0.0" \
  --emergency true
```

#### Option B: Deploy Patched Version

```bash
# Deploy v2.0.1 with fix
npx hardhat run scripts/deploy-new-implementation.ts \
  --contract LiquidityHub \
  --version 2.0.1

# Propose upgrade to patched version
npx hardhat run scripts/propose-upgrade.ts \
  --target 0x<PROXY_ADDRESS> \
  --implementation 0x<V2.0.1_ADDRESS> \
  --emergency true
```

### Scenario 2: Data Corruption Detected

#### 1. Pause Contract Immediately

```bash
npx hardhat run scripts/emergency-pause.ts \
  --network mainnet \
  --contract 0x<PROXY_ADDRESS>
```

#### 2. Assess Damage

```bash
npx hardhat run scripts/audit-storage.ts \
  --network mainnet \
  --contract 0x<PROXY_ADDRESS> \
  --block-start <UPGRADE_BLOCK> \
  --block-end <CURRENT_BLOCK>
```

#### 3. Restore from Snapshot

```bash
# Deploy new implementation with storage restore logic
npx hardhat run scripts/deploy-restore-impl.ts

# Execute restore
npx hardhat run scripts/restore-storage.ts \
  --snapshot <SNAPSHOT_FILE> \
  --proxy 0x<PROXY_ADDRESS>
```

#### 4. Verify Restoration

```bash
npx hardhat run scripts/verify-storage.ts \
  --before <SNAPSHOT_FILE> \
  --after <CURRENT_STATE>
```

---

## Testing Requirements

### Unit Tests (Pre-Upgrade)

```bash
forge test --match-contract LiquidityHubV2Test
```

**Coverage Requirements:**
- Line coverage: > 95%
- Branch coverage: > 90%
- Function coverage: 100%

### Storage Layout Tests

```solidity
// test/foundry/UpgradeScenarios.t.sol
function testUpgradePreservesStorage() public {
    // Deploy V1
    LiquidityHubV1 v1 = new LiquidityHubV1();
    
    // Set state
    v1.setTotalSupply(1000e18);
    
    // Upgrade to V2
    LiquidityHubV2 v2 = LiquidityHubV2(address(v1));
    proxy.upgradeToAndCall(address(new LiquidityHubV2()), "");
    
    // Verify state preserved
    assertEq(v2.totalSupply(), 1000e18);
}
```

### Integration Tests (Post-Upgrade)

```bash
npm run test:integration:mainnet
```

**Test Cases:**
1. All existing user positions intact
2. Supply/borrow operations work
3. Flash loans executable
4. XRPL bridge operational
5. Aave adapter functional
6. Governance proposals submittable

### Regression Tests

```bash
npm run test:regression
```

**Validates:**
- No performance degradation
- Gas costs within acceptable range
- Event emissions unchanged
- External integrations unaffected

---

## Upgrade Governance

### PERMISSIONED Contracts

**Governance:** 3-of-5 Multisig

**Signers:**
1. Institutional Partner A
2. Institutional Partner B
3. Unykorn Foundation
4. External Security Auditor
5. Community Representative

**Process:**
1. Proposal submitted by development team
2. Technical review by security auditor
3. Business review by institutional partners
4. Community notification (48h before execution)
5. Multisig approval (3 signatures required)
6. Timelock expiration (48 hours)
7. Execution by any signer

### PERMISSIONLESS Contracts

**Governance:** DAO Voting via GovHub

**Process:**
1. Proposal submitted (requires 10,000 governance tokens)
2. Voting delay (2 hours)
3. Voting period (14 days)
4. Quorum requirement (4% of total supply)
5. Majority approval (>50% FOR votes)
6. Execution delay (48 hours)
7. Execution by anyone

---

## Best Practices

### DO

✅ **Always validate storage layouts** before proposing upgrades  
✅ **Test upgrades on testnet** with identical state  
✅ **Document all changes** in proposal descriptions  
✅ **Monitor contracts** for 72 hours post-upgrade  
✅ **Maintain rollback readiness** for 7 days after upgrade  
✅ **Communicate proactively** with users  

### DON'T

❌ **Rush upgrades** without proper testing  
❌ **Skip storage validation** ("it looks fine")  
❌ **Deploy during high traffic** periods  
❌ **Ignore gas cost increases** (>20% = red flag)  
❌ **Upgrade multiple contracts** simultaneously  
❌ **Forget to update documentation**  

---

## Support & Escalation

- **Upgrade Questions**: upgrades@unykorn.com
- **Security Issues**: security@unykorn.com
- **Emergency Hotline**: +1-XXX-XXX-XXXX (24/7)

---

**End of Upgrade Guide**
