# Deployment Guide - Unykorn RWA Platform

**Target Network:** Unykorn Mainnet (Chain ID: 1337)  
**Last Updated:** November 24, 2025  
**Deployment Time:** ~45 minutes (full suite)

---

## Table of Contents

1. [Pre-Deployment Preparation](#pre-deployment-preparation)
2. [Environment Configuration](#environment-configuration)
3. [Deployment Sequence](#deployment-sequence)
4. [Post-Deployment Verification](#post-deployment-verification)
5. [Monitoring Setup](#monitoring-setup)
6. [Rollback Procedures](#rollback-procedures)
7. [Maintenance & Upgrades](#maintenance--upgrades)

---

## Pre-Deployment Preparation

### Infrastructure Requirements

**Minimum Requirements:**
- Node.js v18.0.0+
- npm v9.0.0+
- Git v2.30+
- 4GB RAM
- 10GB available disk space

**Recommended Setup:**
- Dedicated deployment machine (Ubuntu 22.04 LTS)
- Hardware security module (HSM) for key management
- Redundant RPC endpoints
- Monitoring infrastructure (Prometheus + Grafana)

### Security Checklist

- [ ] Admin private keys stored in hardware wallet or HSM
- [ ] Multi-signature wallet configured (3-of-5 minimum)
- [ ] Emergency pause keys secured offline
- [ ] Deployment machine hardened (firewall, SSH keys only)
- [ ] VPN/bastion host for RPC access
- [ ] Audit report reviewed and all issues resolved
- [ ] Insurance coverage obtained (optional)
- [ ] Legal compliance verified for target jurisdictions

### Key Management

Generate secure keys for:

```bash
# Generate deployment key (use hardware wallet in production!)
npx hardhat generate-keys --role deployer

# Generate admin keys (3-of-5 multi-sig recommended)
npx hardhat generate-keys --role admin --count 5

# Generate notary keys
npx hardhat generate-keys --role notary --count 3

# Generate compliance officer keys
npx hardhat generate-keys --role compliance --count 2
```

**⚠️ CRITICAL:** Never expose private keys in `.env` files on shared systems. Use:
- Hardware wallets (Ledger, Trezor)
- Cloud HSM (AWS KMS, Azure Key Vault)
- Encrypted key stores with strong passphrases

---

## Environment Configuration

### Step 1: Clone Repository

```bash
git clone https://github.com/unykorn/mainnet-1337.git
cd unykorn-mainnet-1337
```

### Step 2: Install Dependencies

```bash
npm install

# Verify installation
npx hardhat --version
# Should output: Hardhat version 2.19.x
```

### Step 3: Configure `.env`

```bash
cp .env.example .env
```

Edit `.env` with your deployment parameters:

```bash
# Network Configuration
MAINNET_RPC_URL=http://3.226.97.70:8545
MAINNET_BACKUP_RPC=http://backup-rpc.unykorn.com:8545
CHAIN_ID=1337

# Deployment Keys (use hardware wallet or HSM in production)
DEPLOYER_PRIVATE_KEY=0x...
ADMIN_ADDRESS=0x...  # Multi-sig wallet address

# Role Addresses
NOTARY_ADDRESS_1=0x...
NOTARY_ADDRESS_2=0x...
NOTARY_ADDRESS_3=0x...
COMPLIANCE_OFFICER_1=0x...
COMPLIANCE_OFFICER_2=0x...

# Protocol Parameters
PROTOCOL_FEE=100                    # 1% (in basis points)
LIQUIDATION_THRESHOLD=12000         # 120% collateralization
LIQUIDATION_BONUS=500               # 5% liquidator bonus
MAX_VALUATION=1000000000000000000000000000  # $1B cap (18 decimals)

# Monitoring & Alerts
GRAFANA_API_KEY=your_grafana_key
PROMETHEUS_ENDPOINT=http://monitoring.unykorn.com:9090
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/...
PAGERDUTY_API_KEY=your_pagerduty_key

# Block Explorer (for verification)
BLOCKSCOUT_URL=https://explorer.unykorn.com
BLOCKSCOUT_API_KEY=your_api_key  # if required

# Optional: Etherscan-style verification
ETHERSCAN_API_KEY=your_key_for_compatibility
```

### Step 4: Validate Configuration

```bash
npx hardhat validate-config

# Output:
# ✅ RPC endpoint reachable
# ✅ Deployer account funded (balance: 10.5 ETH)
# ✅ Admin address valid
# ✅ All role addresses configured
# ✅ Protocol parameters within safe ranges
# ⚠️ Warning: Using private key directly (consider hardware wallet)
```

---

## Deployment Sequence

### Overview

The deployment consists of 8 sequential scripts that must be run in order:

1. `00_setup.js` - Initial setup and validation
2. `01_deploy_SystemConfig.js` - Protocol configuration contract
3. `02_deploy_ComplianceRegistry.js` - KYC/AML registry
4. `03_deploy_VaultProofNFT.js` - Physical asset NFTs
5. `04_deploy_CollateralManager.js` - Collateral management
6. `05_deploy_UnyUSDStablecoin.js` - Stablecoin contract
7. `06_deploy_FractionalRWA.js` - Fractional ownership
8. `07_wire_SystemConfig.js` - Final wiring and permissions

### Automated Deployment (Recommended)

```bash
# Dry run (simulate without broadcasting)
npm run deploy:dry-run

# Review output, then deploy to mainnet
npm run deploy:mainnet

# Monitor deployment progress
tail -f logs/deployment-$(date +%Y%m%d).log
```

The automated script will:
- Execute all deployment scripts in sequence
- Verify each contract deployment
- Save addresses to `deployments/unykorn-mainnet.json`
- Generate deployment report
- Run post-deployment sanity checks

**Expected Output:**

```
🚀 Starting Unykorn RWA Platform Deployment
Network: unykorn-mainnet (Chain ID: 1337)
Deployer: 0x1234...5678
Balance: 10.5 ETH

[1/8] Running 00_setup.js...
✅ Setup complete (30s)

[2/8] Deploying SystemConfig...
📝 Transaction: 0xabc...def
⏳ Waiting for confirmation...
✅ SystemConfig deployed to: 0x9876...5432 (45s)

[3/8] Deploying ComplianceRegistry...
✅ ComplianceRegistry deployed to: 0x8765...4321 (40s)

[... continues for all contracts ...]

[8/8] Wiring SystemConfig...
✅ All contracts wired successfully (20s)

🎉 Deployment Complete!
Total time: 6 minutes 30 seconds
Gas used: 12.5M (~$25 at 2 gwei)

📋 Deployment Summary:
SystemConfig:        0x9876...5432
ComplianceRegistry:  0x8765...4321
VaultProofNFT:       0x7654...3210
CollateralManager:   0x6543...2109
UnyUSDStablecoin:    0x5432...1098
FractionalRWA:       0x4321...0987

Addresses saved to: deployments/unykorn-mainnet.json
```

### Manual Deployment (Step-by-Step)

If you prefer manual control:

#### Step 1: Setup

```bash
npx hardhat run scripts/deploy/00_setup.js --network unykorn
```

Validates:
- Network connectivity
- Deployer balance (minimum 5 ETH recommended)
- Contract compilation

#### Step 2: Deploy SystemConfig

```bash
npx hardhat run scripts/deploy/01_deploy_SystemConfig.js --network unykorn

# Verify deployment
npx hardhat verify --network unykorn SYSTEM_CONFIG_ADDRESS "ADMIN_ADDRESS"
```

#### Step 3: Deploy ComplianceRegistry

```bash
npx hardhat run scripts/deploy/02_deploy_ComplianceRegistry.js --network unykorn

npx hardhat verify --network unykorn COMPLIANCE_REGISTRY_ADDRESS "ADMIN_ADDRESS"
```

#### Step 4: Deploy VaultProofNFT

```bash
npx hardhat run scripts/deploy/03_deploy_VaultProofNFT.js --network unykorn

npx hardhat verify --network unykorn VAULT_NFT_ADDRESS "ADMIN_ADDRESS" "COMPLIANCE_REGISTRY_ADDRESS"
```

#### Step 5: Deploy CollateralManager

```bash
npx hardhat run scripts/deploy/04_deploy_CollateralManager.js --network unykorn

npx hardhat verify --network unykorn COLLATERAL_MANAGER_ADDRESS \
  "VAULT_NFT_ADDRESS" "SYSTEM_CONFIG_ADDRESS" "ADMIN_ADDRESS"
```

#### Step 6: Deploy UnyUSDStablecoin

```bash
npx hardhat run scripts/deploy/05_deploy_UnyUSDStablecoin.js --network unykorn

npx hardhat verify --network unykorn STABLECOIN_ADDRESS \
  "COMPLIANCE_REGISTRY_ADDRESS" "ADMIN_ADDRESS"
```

#### Step 7: Deploy FractionalRWA

```bash
npx hardhat run scripts/deploy/06_deploy_FractionalRWA.js --network unykorn

npx hardhat verify --network unykorn FRACTIONAL_RWA_ADDRESS \
  "VAULT_NFT_ADDRESS" "COMPLIANCE_REGISTRY_ADDRESS" "ADMIN_ADDRESS"
```

#### Step 8: Wire Contracts

```bash
npx hardhat run scripts/deploy/07_wire_SystemConfig.js --network unykorn

# This script:
# - Grants MINTER_ROLE to CollateralManager on UnyUSDStablecoin
# - Grants NOTARY_ROLE to configured notaries on VaultProofNFT
# - Grants COMPLIANCE_ROLE to officers on ComplianceRegistry
# - Sets CollateralManager address in SystemConfig
# - Transfers ownership to multi-sig wallet
```

---

## Post-Deployment Verification

### Automated Verification

```bash
npm run verify:deployment

# Checks:
# ✅ All contracts deployed
# ✅ Contract verification on block explorer
# ✅ Role assignments correct
# ✅ Parameter configuration matches .env
# ✅ Ownership transferred to multi-sig
# ✅ Contracts not paused
# ✅ Integration tests pass
```

### Manual Verification Steps

#### 1. Check Deployment Addresses

```bash
cat deployments/unykorn-mainnet.json

# Verify each address on block explorer:
# https://explorer.unykorn.com/address/CONTRACT_ADDRESS
```

#### 2. Verify Roles

```bash
npx hardhat console --network unykorn
```

```javascript
const systemConfig = await ethers.getContractAt("SystemConfig", "SYSTEM_CONFIG_ADDRESS");

// Check admin role
const ADMIN_ROLE = await systemConfig.ADMIN_ROLE();
const hasAdmin = await systemConfig.hasRole(ADMIN_ROLE, "ADMIN_ADDRESS");
console.log("Admin role assigned:", hasAdmin); // Should be true

// Check notary role on VaultProofNFT
const vaultNFT = await ethers.getContractAt("VaultProofNFT", "VAULT_NFT_ADDRESS");
const NOTARY_ROLE = await vaultNFT.NOTARY_ROLE();
const hasNotary = await vaultNFT.hasRole(NOTARY_ROLE, "NOTARY_ADDRESS");
console.log("Notary role assigned:", hasNotary); // Should be true
```

#### 3. Test Basic Operations

```bash
# Run integration test suite on mainnet
npx hardhat test test/rwa/rwa_end_to_end.spec.js --network unykorn

# Run simulation scripts
npx hardhat run scripts/simulate/simulate_rwa_flow.js --network unykorn
```

#### 4. Verify Parameters

```javascript
// In hardhat console
const protocolFee = await systemConfig.protocolFee();
console.log("Protocol fee:", protocolFee.toString(), "bps"); // Should match .env

const liquidationThreshold = await systemConfig.liquidationThreshold();
console.log("Liquidation threshold:", liquidationThreshold.toString(), "bps"); // Should match .env
```

---

## Monitoring Setup

### Prometheus Metrics

Configure Prometheus to scrape contract metrics:

```yaml
# prometheus.yml
scrape_configs:
  - job_name: 'unykorn-contracts'
    static_configs:
      - targets: ['monitoring.unykorn.com:9090']
    metrics_path: '/metrics'
    scrape_interval: 30s
```

Exposed metrics:
- `unykorn_collateral_deposits_total`
- `unykorn_liquidations_total`
- `unykorn_stablecoin_minted_total`
- `unykorn_health_factor_avg`
- `unykorn_gas_price_gwei`

### Grafana Dashboards

Import pre-built dashboard:

```bash
curl -X POST http://grafana.unykorn.com:3000/api/dashboards/import \
  -H "Authorization: Bearer $GRAFANA_API_KEY" \
  -H "Content-Type: application/json" \
  -d @monitoring/grafana-dashboard.json
```

Dashboard includes:
- Total Value Locked (TVL)
- Active positions
- Liquidation events
- Health factor distribution
- Transaction volume
- Gas usage trends

### Alert Rules

Configure alerts in `monitoring/alerts.yml`:

```yaml
groups:
  - name: unykorn_critical
    interval: 1m
    rules:
      - alert: HealthFactorCritical
        expr: unykorn_health_factor_avg < 1.1
        for: 5m
        annotations:
          summary: "Average health factor critically low"
          description: "System-wide health factor is {{ $value }}, approaching liquidation threshold"

      - alert: MassLiquidation
        expr: rate(unykorn_liquidations_total[1h]) > 100
        for: 5m
        annotations:
          summary: "Mass liquidation event detected"

      - alert: ContractPaused
        expr: unykorn_system_paused == 1
        annotations:
          summary: "Emergency pause activated"
```

### Slack Integration

```bash
# Configure webhook in .env
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/...

# Test alert
npx hardhat run scripts/test-alert.js --network unykorn
```

---

## Rollback Procedures

### Emergency Pause

If critical issues are detected post-deployment:

```bash
# Connect with admin key
npx hardhat console --network unykorn
```

```javascript
const systemConfig = await ethers.getContractAt("SystemConfig", "SYSTEM_CONFIG_ADDRESS");

// Pause entire system
await systemConfig.pauseSystem();
console.log("System paused");

// Pause individual contracts
const collateralManager = await ethers.getContractAt("CollateralManager", "COLLATERAL_MANAGER_ADDRESS");
await collateralManager.pause();
```

### Redeployment

If redeployment is necessary:

1. **Pause all contracts** (as above)
2. **Document issue** in incident report
3. **Fix vulnerability** in code
4. **Redeploy affected contracts**:

```bash
# Example: Redeploy CollateralManager
npx hardhat run scripts/deploy/04_deploy_CollateralManager.js --network unykorn

# Update SystemConfig with new address
npx hardhat console --network unykorn
```

```javascript
const systemConfig = await ethers.getContractAt("SystemConfig", "SYSTEM_CONFIG_ADDRESS");
await systemConfig.setCollateralManager("NEW_COLLATERAL_MANAGER_ADDRESS");
```

5. **Re-wire permissions** (run 07_wire_SystemConfig.js)
6. **Verify fixes** with test suite
7. **Unpause system** gradually (monitor closely)

### Data Migration

If user data needs migration:

```bash
# Export existing state
npx hardhat run scripts/export-state.js --network unykorn > state-backup.json

# Deploy new contracts
npm run deploy:mainnet

# Import state to new contracts
npx hardhat run scripts/import-state.js --network unykorn --file state-backup.json
```

---

## Maintenance & Upgrades

### Transparent Proxy Pattern (Future)

Contracts are currently non-upgradeable. To enable upgrades:

```bash
# Deploy proxy contracts
npx hardhat run scripts/deploy/upgrade/deploy-proxies.js --network unykorn

# Upgrade implementation
npx hardhat run scripts/deploy/upgrade/upgrade-implementation.js --network unykorn \
  --proxy PROXY_ADDRESS \
  --new-impl NEW_IMPLEMENTATION_ADDRESS
```

### Parameter Updates

Update protocol parameters via multi-sig:

```javascript
// Propose parameter change (requires 3-of-5 multi-sig approval)
const systemConfig = await ethers.getContractAt("SystemConfig", "SYSTEM_CONFIG_ADDRESS");

// Update protocol fee (requires 48-hour timelock)
await systemConfig.proposeProtocolFeeUpdate(150); // Propose 1.5% fee
// Wait 48 hours...
await systemConfig.executeProtocolFeeUpdate();
```

### Regular Maintenance Tasks

**Daily:**
- Monitor health factors
- Check for stuck transactions
- Review alert notifications

**Weekly:**
- Audit compliance registry updates
- Review liquidation events
- Check gas price trends

**Monthly:**
- Rotate notary keys (best practice)
- Review and update IPFS pinning
- Conduct internal security review
- Update dependencies (`npm audit`)

---

## Deployment Troubleshooting

### Common Issues

#### 1. "Nonce too high" Error

```bash
# Reset account nonce
npx hardhat reset-nonce --network unykorn --account $DEPLOYER_ADDRESS
```

#### 2. Out of Gas

Increase gas limit in `hardhat.config.js`:

```javascript
networks: {
  unykorn: {
    gas: 8000000,  // Increase from default
    gasPrice: 2000000000  // 2 gwei
  }
}
```

#### 3. RPC Timeout

```bash
# Switch to backup RPC in .env
MAINNET_RPC_URL=http://backup-rpc.unykorn.com:8545
```

#### 4. Contract Verification Failed

```bash
# Manually verify on block explorer
npx hardhat verify --network unykorn \
  --contract contracts/SystemConfig.sol:SystemConfig \
  CONTRACT_ADDRESS \
  "CONSTRUCTOR_ARG_1" "CONSTRUCTOR_ARG_2"
```

---

## Support & Resources

- **Documentation:** [https://docs.unykorn.com/deployment](https://docs.unykorn.com/deployment)
- **Discord:** `#deployment-support` channel
- **Emergency Contact:** ops@unykorn.com
- **GitHub Issues:** [Report deployment issues](https://github.com/unykorn/mainnet-1337/issues)

---

## Appendix: Deployment Checklist

**Pre-Deployment:**
- [ ] All tests passing locally
- [ ] Security audit completed
- [ ] Keys secured (hardware wallet/HSM)
- [ ] Multi-sig wallet configured
- [ ] `.env` configured correctly
- [ ] RPC endpoints tested
- [ ] Monitoring infrastructure ready

**During Deployment:**
- [ ] Run dry-run deployment
- [ ] Execute automated deployment script
- [ ] Monitor for errors
- [ ] Save deployment addresses
- [ ] Verify contracts on explorer

**Post-Deployment:**
- [ ] Run verification script
- [ ] Test basic operations
- [ ] Configure monitoring alerts
- [ ] Transfer ownership to multi-sig
- [ ] Announce deployment (Discord, Twitter)
- [ ] Update frontend with new addresses
- [ ] Conduct post-deployment security check
- [ ] Begin 30-day monitoring period

---

*Deployment completed: November 24, 2025*
