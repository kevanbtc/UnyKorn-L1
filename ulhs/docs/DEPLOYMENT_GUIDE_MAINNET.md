# ULHS Mainnet Deployment Guide

## Production Deployment Procedures

**Version:** 1.0.0  
**Last Updated:** 2025  
**Chain:** Unykorn Mainnet (Chain ID 1337)

---

## Table of Contents

1. [Pre-Deployment Checklist](#pre-deployment-checklist)
2. [Environment Setup](#environment-setup)
3. [Contract Deployment Sequence](#contract-deployment-sequence)
4. [Post-Deployment Verification](#post-deployment-verification)
5. [Security Considerations](#security-considerations)
6. [Rollback Procedures](#rollback-procedures)

---

## Pre-Deployment Checklist

### Infrastructure Requirements

- [ ] Node running Hyperledger Besu 24.1.0+
- [ ] RPC endpoint: `https://rpc.unykorn.org`
- [ ] Deployer wallet with sufficient UNY for gas
- [ ] Multi-signature wallet for admin operations
- [ ] Hardware security module (HSM) for private keys (production)

### Code Validation

- [ ] All Solidity contracts compiled without errors
- [ ] Foundry test suite passes 100%
- [ ] Integration tests complete successfully
- [ ] Storage layout validation complete
- [ ] Security audit report reviewed
- [ ] Gas optimization analysis complete

### Operational Readiness

- [ ] Monitoring infrastructure deployed
- [ ] Alert systems configured
- [ ] Backup/recovery procedures documented
- [ ] Incident response team identified
- [ ] Rollback procedures tested

---

## Environment Setup

### 1. Install Dependencies

```bash
cd ulhs/
npm install
```

### 2. Configure Environment Variables

Create `.env` file:

```env
# Network Configuration
RPC_URL=https://rpc.unykorn.org
CHAIN_ID=1337

# Deployer Account
PRIVATE_KEY=<deployer_private_key>
DEPLOYER_ADDRESS=<deployer_address>

# Multi-Sig Configuration
MULTISIG_ADDRESS=<multisig_address>
MULTISIG_THRESHOLD=3

# Oracle Addresses (Chainlink on Unykorn)
PRICE_ORACLE_ADDRESS=<chainlink_price_oracle>
POF_ORACLE_ADDRESS=<pof_oracle>

# Aave Integration (if available on Unykorn)
AAVE_POOL_ADDRESS=<aave_pool>
AAVE_ORACLE_ADDRESS=<aave_oracle>

# Governance Parameters
VOTING_DELAY=7200        # 2 hours (blocks)
VOTING_PERIOD=50400      # 14 days (blocks)
EXECUTION_DELAY=172800   # 48 hours (seconds)
TIMELOCK_DURATION=172800 # 48 hours (seconds)

# Emergency Contacts
EMERGENCY_ADMIN=<emergency_admin_address>
```

### 3. Verify Network Connection

```bash
npx hardhat run scripts/verify-network.ts --network mainnet
```

Expected output:
```
✓ Connected to Unykorn Mainnet (Chain ID: 1337)
✓ RPC endpoint responsive
✓ Block height: <current_block>
✓ Deployer balance: <balance> UNY
```

---

## Contract Deployment Sequence

### Phase 1: Core Infrastructure (Registries)

#### Deploy 001: AssetRegistry

```bash
npx hardhat run scripts/deploy/001-deploy-asset-registry.ts --network mainnet
```

**Estimated Gas:** ~1,500,000 gas  
**Verification:**
- Contract deployed successfully
- Admin role assigned to multisig
- Initial assets registered (if any)

**Record Deployment:**
```
AssetRegistry: 0x...
Transaction: 0x...
Block: <block_number>
```

#### Deploy 002: ComplianceRegistry

```bash
npx hardhat run scripts/deploy/002-deploy-compliance-registry.ts --network mainnet
```

**Estimated Gas:** ~1,800,000 gas  
**Verification:**
- Contract deployed successfully
- Compliance rules configured
- Validator addresses registered

#### Deploy 003: ProofOfFundsRegistry

```bash
npx hardhat run scripts/deploy/003-deploy-pof-registry.ts --network mainnet
```

**Estimated Gas:** ~2,000,000 gas  
**Verification:**
- Contract deployed successfully
- Initial attesters approved
- Oracle integration verified

#### Deploy 004: HubRegistry

```bash
npx hardhat run scripts/deploy/004-deploy-hub-registry.ts --network mainnet
```

**Estimated Gas:** ~1,200,000 gas  
**Verification:**
- Contract deployed successfully
- Hub registration permissioning configured

---

### Phase 2: Core Protocol

#### Deploy 005: LiquidityHub (PERMISSIONED)

```bash
npx hardhat run scripts/deploy/005-deploy-liquidity-hub-permissioned.ts --network mainnet
```

**Estimated Gas:** ~3,500,000 gas  
**Parameters:**
- Hub ID: "PERMISSIONED_HUB_001"
- Mode: PERMISSIONED (0)
- Admin: Multisig address
- Risk parameters: Conservative institutional settings

**Verification:**
- Hub registered in HubRegistry
- Credit line system operational
- Asset registry integration verified

#### Deploy 006: SpokeBase (PERMISSIONED Template)

```bash
npx hardhat run scripts/deploy/006-deploy-spoke-permissioned.ts --network mainnet
```

**Estimated Gas:** ~2,800,000 gas  
**Parameters:**
- Spoke ID: "PERMISSIONED_SPOKE_001"
- Associated Hub: PERMISSIONED_HUB_001
- Compliance checks enabled
- PoF validation enabled

#### Deploy 006b: LiquidityHub (PERMISSIONLESS)

```bash
npx hardhat run scripts/deploy/006b-deploy-liquidity-hub-permissionless.ts --network mainnet
```

**Estimated Gas:** ~3,200,000 gas  
**Parameters:**
- Hub ID: "PERMISSIONLESS_HUB_001"
- Mode: PERMISSIONLESS (1)
- Admin: DAO governance contract (deployed later)
- Risk parameters: Standard DeFi settings

#### Deploy 006c: SpokeBase (PERMISSIONLESS Template)

```bash
npx hardhat run scripts/deploy/006c-deploy-spoke-permissionless.ts --network mainnet
```

**Estimated Gas:** ~2,600,000 gas  
**Parameters:**
- Spoke ID: "PERMISSIONLESS_SPOKE_001"
- Associated Hub: PERMISSIONLESS_HUB_001
- Compliance checks disabled
- PoF validation optional

---

### Phase 3: External Integrations

#### Deploy 007: XRPLGateway

```bash
npx hardhat run scripts/deploy/007-deploy-xrpl-gateway.ts --network mainnet
```

**Estimated Gas:** ~2,200,000 gas  
**Integration Points:**
- XRPL RPC endpoint configured
- Proof validation oracle set
- Bridge limits configured

**Verification:**
- Test mint operation (small amount)
- Test burn operation
- Verify event emissions

#### Deploy 008: AaveConnector

```bash
npx hardhat run scripts/deploy/008-deploy-aave-connector.ts --network mainnet
```

**Estimated Gas:** ~1,800,000 gas  
**Dependencies:**
- Aave Pool address verified
- Flash loan capabilities tested

---

### Phase 4: Aave Adapters (NEW)

#### Deploy 009: AaveAdapter

```bash
npx hardhat run scripts/deploy/009-deploy-aave-adapter.ts --network mainnet
```

**Estimated Gas:** ~2,500,000 gas  
**Configuration:**
- Default Spoke: PERMISSIONED_SPOKE_001
- Hub references configured
- Interface compatibility verified

#### Deploy 010: HubCreditOracle

```bash
npx hardhat run scripts/deploy/010-deploy-hub-credit-oracle.ts --network mainnet
```

**Estimated Gas:** ~2,000,000 gas  
**Configuration:**
- Aave Price Oracle integration
- Oracle role granted to monitoring service
- Initial Hub credit data registered

#### Deploy 011: AaveCrossLiquidityBridge

```bash
npx hardhat run scripts/deploy/011-deploy-aave-bridge.ts --network mainnet
```

**Estimated Gas:** ~2,800,000 gas  
**Configuration:**
- Aave Pool address set
- ULHS Hub address set
- Supported assets configured
- Max bridge amounts set

---

### Phase 5: Governance & Upgrades (NEW)

#### Deploy 012: StorageValidator

```bash
npx hardhat run scripts/deploy/012-deploy-storage-validator.ts --network mainnet
```

**Estimated Gas:** ~1,500,000 gas  
**Initial Data:**
- Register storage layouts for all deployed contracts
- Validate current layouts

#### Deploy 013: UpgradeController

```bash
npx hardhat run scripts/deploy/013-deploy-upgrade-controller.ts --network mainnet
```

**Estimated Gas:** ~2,200,000 gas  
**Configuration:**
- Timelock: 48 hours
- Required approvals: 3 (for multisig)
- Storage validator address set
- Emergency role granted to incident response team

#### Deploy 014: GovHub

```bash
npx hardhat run scripts/deploy/014-deploy-govhub.ts --network mainnet
```

**Estimated Gas:** ~2,500,000 gas  
**Configuration:**
- Voting delay: 2 hours
- Voting period: 14 days
- Execution delay: 48 hours
- Multisig threshold: 3
- Initial multisig signers registered

---

## Post-Deployment Verification

### 1. Automated Verification

```bash
npx hardhat run scripts/verify-deployment.ts --network mainnet
```

Checks:
- All contracts deployed successfully
- All addresses recorded
- Proxy initialization verified
- Role assignments correct
- Inter-contract links operational

### 2. Integration Tests

```bash
npm run test:integration:mainnet
```

Tests:
- End-to-end supply/borrow flow (PERMISSIONED)
- End-to-end supply/borrow flow (PERMISSIONLESS)
- XRPL mint/burn cycle
- Aave flash loan execution
- Aave adapter interface compatibility
- Bridge push/pull operations
- Governance proposal submission and execution

### 3. Security Validation

```bash
npx hardhat run scripts/security-audit.ts --network mainnet
```

Checks:
- No admin keys in EOA wallets
- All critical functions behind multisig
- Timelock enforced on upgrades
- Emergency pause functional
- Rate limiting active

---

## Security Considerations

### Admin Key Management

1. **Multisig Wallet**: All admin operations require 3-of-5 signatures
2. **HSM Storage**: Private keys stored in hardware security modules
3. **Key Rotation**: Admin keys rotated quarterly
4. **Emergency Keys**: Separate emergency admin with limited powers

### Monitoring & Alerts

1. **Real-Time Monitoring**:
   - Contract balance changes
   - Large transactions (>$100k)
   - Failed transactions
   - Unusual activity patterns

2. **Alert Channels**:
   - PagerDuty for critical alerts
   - Slack for warnings
   - Email for daily summaries

3. **Metrics Tracked**:
   - Total Value Locked (TVL)
   - Utilization rates (Hub and Spoke)
   - Health factors
   - Gas consumption
   - Failed transaction rate

### Emergency Procedures

1. **Pause Protocol**:
   ```bash
   npx hardhat run scripts/emergency-pause.ts --network mainnet
   ```

2. **Emergency Withdrawal**:
   ```bash
   npx hardhat run scripts/emergency-withdraw.ts --network mainnet --asset <ASSET> --recipient <SAFE_ADDRESS>
   ```

3. **Incident Response Team**:
   - On-call rotation 24/7
   - Response time SLA: < 15 minutes
   - Escalation procedures documented

---

## Rollback Procedures

### Scenario 1: Contract Bug Discovered

1. **Pause Affected Contracts**:
   ```bash
   npx hardhat run scripts/pause-contract.ts --network mainnet --contract <ADDRESS>
   ```

2. **Initiate Upgrade Proposal**:
   ```bash
   npx hardhat run scripts/propose-upgrade.ts --network mainnet --target <CONTRACT> --implementation <NEW_IMPL>
   ```

3. **Fast-Track Approval** (if emergency):
   ```bash
   npx hardhat run scripts/emergency-upgrade.ts --network mainnet --proposal <ID>
   ```

4. **Execute Upgrade**:
   ```bash
   npx hardhat run scripts/execute-upgrade.ts --network mainnet --proposal <ID>
   ```

5. **Verify Fix**:
   ```bash
   npm run test:integration:mainnet
   ```

6. **Resume Operations**:
   ```bash
   npx hardhat run scripts/unpause-contract.ts --network mainnet --contract <ADDRESS>
   ```

### Scenario 2: Total System Failure

1. **Emergency Pause All**:
   ```bash
   npx hardhat run scripts/emergency-shutdown.ts --network mainnet
   ```

2. **Assess Damage**:
   - Review all transactions since deployment
   - Identify affected users
   - Calculate total exposure

3. **Recovery Plan**:
   - Deploy fixed contracts to new addresses
   - Migrate user positions
   - Reimburse affected users (if necessary)

4. **Communication**:
   - Notify all users via dashboard banner
   - Post-mortem report within 48 hours
   - Regular updates during recovery

---

## Deployment Cost Estimates

| Phase | Contracts | Estimated Gas | Cost (10 Gwei) |
|-------|-----------|---------------|-----------------|
| Phase 1 | 4 | ~6,500,000 | ~0.065 ETH |
| Phase 2 | 4 | ~12,100,000 | ~0.121 ETH |
| Phase 3 | 2 | ~4,000,000 | ~0.040 ETH |
| Phase 4 | 3 | ~7,300,000 | ~0.073 ETH |
| Phase 5 | 3 | ~6,200,000 | ~0.062 ETH |
| **TOTAL** | **16** | **~36,100,000** | **~0.361 ETH** |

*Note: Actual costs may vary based on network congestion and contract complexity.*

---

## Support & Contact

- **Technical Support**: devops@unykorn.com
- **Security Issues**: security@unykorn.com
- **Documentation**: https://docs.unykorn.com/ulhs
- **Status Page**: https://status.unykorn.com

---

## Appendix: Deployment Addresses

Record all deployed contract addresses here:

```json
{
  "AssetRegistry": "0x...",
  "ComplianceRegistry": "0x...",
  "ProofOfFundsRegistry": "0x...",
  "HubRegistry": "0x...",
  "LiquidityHub_Permissioned": "0x...",
  "LiquidityHub_Permissionless": "0x...",
  "SpokeBase_Permissioned": "0x...",
  "SpokeBase_Permissionless": "0x...",
  "XRPLGateway": "0x...",
  "AaveConnector": "0x...",
  "AaveAdapter": "0x...",
  "HubCreditOracle": "0x...",
  "AaveCrossLiquidityBridge": "0x...",
  "StorageValidator": "0x...",
  "UpgradeController": "0x...",
  "GovHub": "0x..."
}
```

---

**End of Deployment Guide**
