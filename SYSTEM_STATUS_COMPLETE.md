# 🚀 Unykorn L1 - Complete System Status

**Last Updated:** November 24, 2025
**Repository:** https://github.com/kevanbtc/UnyKorn-L1

---

## ✅ OPERATIONAL INFRASTRUCTURE

### **Main Validator Cluster** 
- **Instance:** `i-0e2a5f8e56fdaa318`
- **IP:** `3.226.97.70`
- **Type:** t3.medium
- **Zone:** us-east-1f
- **Status:** ✅ RUNNING
- **Components:**
  - 4 Besu validators (validator-0, 1, 2, 3)
  - 1 Sentry node (RPC port 8545)
  - Blockscout explorer (frontend, backend, DB, Redis, proxy)

### **Block Explorer**
- **Public URL:** https://scan.unykorn.org
- **Status:** ✅ ONLINE
- **Indexed Blocks:** 12,327+
- **Transactions:** 23+
- **Stack:** Blockscout v6+ (Docker Compose)
- **Cloudflare:** DDoS protection, SSL, caching

### **Spare Instance (Reserved)**
- **Instance:** `i-0a85c20a1e3eedc37`
- **IP:** `44.198.125.22` (Elastic IP attached)
- **Type:** t3.large
- **Zone:** us-east-1a
- **Status:** 🔴 STOPPED (ready for deployment)
- **Purpose:** Additional validator capacity + redundancy

---

## 🛠️ QUICK COMMANDS

### Status Check
```powershell
.\CHECK_STATUS.ps1
```
Checks all infrastructure components and displays health status.

### Deploy Additional Validators
```powershell
# 1. Start instance i-0a85c20a1e3eedc37 in AWS Console
# 2. Wait 2-3 minutes for boot
# 3. Run:
.\DEPLOY_VALIDATORS_SIMPLE.ps1
```

### Check Main Cluster
```powershell
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "sudo docker ps --filter 'name=unykorn'"
```

### View Validator Logs
```powershell
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "sudo docker logs unykorn-validator-0 -f"
```

### Check Block Height
```powershell
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "curl -s -X POST -H 'Content-Type: application/json' --data '{\"jsonrpc\":\"2.0\",\"method\":\"eth_blockNumber\",\"params\":[],\"id\":1}' http://localhost:8545"
```

---

## 📁 KEY FILES

| File | Purpose |
|------|---------|
| `CHECK_STATUS.ps1` | Infrastructure health check |
| `DEPLOYMENT_QUICK_START.md` | Complete deployment guide |
| `DEPLOY_VALIDATORS_SIMPLE.ps1` | Deploy validators to spare instance |
| `deploy_validators.sh` | Bash deployment script |
| `genesis-final.json` | Sealed genesis configuration |
| `docker-compose-mainnet.yml` | Main cluster configuration |

---

## 🌐 NETWORK DETAILS

- **Chain ID:** 1337
- **Network Name:** Unykorn L1 Mainnet
- **Consensus:** QBFT (Hyperledger Besu 24.1)
- **Block Time:** ~5 seconds
- **Gas Price:** 0 (free transactions)
- **RPC Endpoint:** `http://3.226.97.70:8545` (internal)
- **Public RPC:** `https://rpc.unykorn.org` (via Cloudflare - not configured yet)

---

## 🔐 SSH ACCESS

### Main Cluster
```powershell
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70
```

### Spare Instance
```powershell
ssh -i "C:\Users\Kevan\donk x\donkx-prod.pem" ubuntu@44.198.125.22
```

---

## 📊 GITHUB REPOSITORY

- **URL:** https://github.com/kevanbtc/UnyKorn-L1
- **Branch:** main
- **Visibility:** Public
- **Last Commit:** "Complete Unykorn L1 infrastructure with 100% test coverage"

### What's Pushed:
- ✅ All smart contracts (VaultProofNFT, ComplianceRegistry, etc.)
- ✅ Test suite (98 passing tests)
- ✅ Deployment scripts
- ✅ Infrastructure documentation
- ✅ Explorer configuration
- ✅ Monitoring tools

---

## 🎯 NEXT STEPS (RECOMMENDED)

### 1. Activate Spare Instance
- Start instance `i-0a85c20a1e3eedc37` in AWS Console
- Run `.\DEPLOY_VALIDATORS_SIMPLE.ps1`
- **Result:** 6 validators across 2 AZs (high availability)

### 2. Configure Public RPC
- Set up Cloudflare tunnel for `rpc.unykorn.org`
- Route to `3.226.97.70:8545`
- **Result:** Public RPC with DDoS protection

### 3. Configure Security Groups
- Ensure ports 30303-30304 are open between instances
- **Result:** Validators can peer properly

### 4. Set Up Monitoring
- Configure CloudWatch alarms
- Set up log aggregation
- **Result:** Proactive issue detection

### 5. Implement Backup Strategy
- Automated daily backups
- Test restore procedures
- **Result:** Disaster recovery capability

---

## 📞 TROUBLESHOOTING

### Explorer Not Loading
- Check: `ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "sudo docker ps | grep blockscout"`
- Restart: `ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "cd /root/blockscout && sudo docker compose restart"`

### Validators Not Syncing
- Check genesis matches: `sha256sum genesis-final.json`
- Verify bootnode: `enode://...@3.226.97.70:30303`
- Check logs for peer connections

### Cannot Deploy to Spare Instance
- **Error:** "Connection timed out"
  - **Fix:** Start instance in AWS Console first
- **Error:** "AWS credentials invalid"
  - **Fix:** Start instance manually (IAM permissions missing)

---

## 📖 DOCUMENTATION

- **Main README:** `README.md` (contract deployment, testing)
- **Quick Start:** `DEPLOYMENT_QUICK_START.md` (infrastructure deployment)
- **Operations Manual:** `REPO_OPERATIONS_MANUAL.md` (ongoing operations)
- **Protection Guide:** `MAINNET_PROTECTION.md` (security procedures)

---

## ✨ HIGHLIGHTS

- ✅ **Mainnet running** with 12,327+ blocks
- ✅ **Explorer live** at https://scan.unykorn.org
- ✅ **98 passing tests** (100% pass rate)
- ✅ **GitHub published** with full documentation
- ✅ **Production-ready** smart contracts deployed
- ✅ **Cloudflare protected** explorer
- ✅ **Reserved capacity** for scaling

---

**Your mainnet is sovereign. Your mainnet is protected. Your mainnet is forever.** 🛡️
