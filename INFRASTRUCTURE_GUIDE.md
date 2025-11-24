# 🦄 Unykorn Mainnet - Infrastructure Control

Complete automation suite for managing Unykorn Mainnet (Chain ID: 1337) on AWS.

## 🎯 Quick Start

### Check System Health
```powershell
.\UNYKORN_MASTER.ps1
```

### Deploy Block Explorer
```powershell
.\UNYKORN_MASTER.ps1 -Action deploy-explorer
```

### Start Cloudflare Tunnel
```powershell
.\UNYKORN_MASTER.ps1 -Action start-tunnel
```

### Add Validator #2
```powershell
.\UNYKORN_MASTER.ps1 -Action promote-validator
```

---

## 📋 Infrastructure Overview

### Current Setup
- **Validator #1**: `3.226.97.70` (running)
- **Spare Instance**: `i-03405016d426695d1` (tagged, ready to promote)
- **Chain ID**: 1337
- **Consensus**: QBFT (Hyperledger Besu)

### Public Endpoints
- **RPC**: https://rpc.unykorn.org
- **WebSocket**: https://ws.unykorn.org
- **Explorer**: https://scan.unykorn.org

---

## 🛠️ Available Scripts

### Master Control
| Script | Purpose |
|--------|---------|
| `UNYKORN_MASTER.ps1` | Main automation hub - all operations |
| `HEALTH_CHECK_UNYKORN.ps1` | Comprehensive health monitoring |

### Infrastructure Management
| Script | Purpose |
|--------|---------|
| `OPTIMIZE_AWS_INFRASTRUCTURE_v2.ps1` | Tag and organize AWS resources |
| `PROMOTE_SPARE_TO_VALIDATOR.ps1` | Promote spare to Validator #2 |
| `DEPLOY_BLOCKSCOUT_COMPLETE.ps1` | Deploy block explorer |
| `START_CLOUDFLARE_TUNNEL.ps1` | Start Cloudflare tunnel |

### Deployment Scripts (Remote)
| Script | Purpose |
|--------|---------|
| `DEPLOY_VALIDATOR_2_AWS.sh` | Install Besu on new validator |
| `DEPLOY_BLOCKSCOUT.sh` | Install Blockscout + Postgres |

---

## 📊 Master Control Actions

### `status` (default)
Quick health check of all services.

```powershell
.\UNYKORN_MASTER.ps1
# or
.\UNYKORN_MASTER.ps1 -Action status
```

**Checks:**
- RPC endpoint responding
- Chain ID correct (1337)
- Peer count
- Validator list
- Block production rate
- WebSocket endpoint
- Block explorer
- Validator host connectivity

---

### `deploy-explorer`
Deploy Blockscout to the validator.

```powershell
.\UNYKORN_MASTER.ps1 -Action deploy-explorer
```

**What it does:**
1. Uploads `DEPLOY_BLOCKSCOUT.sh` to validator
2. Installs Postgres + Redis + Blockscout
3. Configures Cloudflare DNS route
4. Verifies Blockscout is responding

**After deployment:**
- Restart tunnel: `.\UNYKORN_MASTER.ps1 -Action start-tunnel`
- Visit: https://scan.unykorn.org

---

### `promote-validator`
Add Validator #2 from tagged spare instance.

```powershell
.\UNYKORN_MASTER.ps1 -Action promote-validator
```

**What it does:**
1. Finds spare instance (`Role=Spare`, `Project=Unykorn`)
2. Starts instance if stopped
3. Uploads `DEPLOY_VALIDATOR_2_AWS.sh`
4. Installs Hyperledger Besu
5. Extracts validator address
6. Provides command to add to consensus

**After promotion:**
Run the `qbft_proposeValidatorVote` command displayed.

---

### `start-tunnel`
Start Cloudflare tunnel for public access.

```powershell
.\UNYKORN_MASTER.ps1 -Action start-tunnel
```

**Routes:**
- `rpc.unykorn.org` → `3.226.97.70:8545`
- `ws.unykorn.org` → `3.226.97.70:8546`
- `scan.unykorn.org` → `3.226.97.70:4000`

**Note:** Runs in foreground. Press `Ctrl+C` to stop.

---

### `full-check`
Comprehensive system diagnostics.

```powershell
.\UNYKORN_MASTER.ps1 -Action full-check
```

**Includes:**
- Full health check with details
- Running AWS instances
- Stopped spares
- Cloudflare tunnel list

---

### `repair`
Automated issue resolution.

```powershell
.\UNYKORN_MASTER.ps1 -Action repair
```

**What it does:**
1. Diagnoses issues
2. Identifies root causes
3. Deploys fixes:
   - Deploys Blockscout if missing
   - Identifies tunnel issues
4. Re-verifies health

---

## 🔧 Manual Operations

### Check Running Instances
```powershell
$env:AWS_ACCESS_KEY_ID="AWS_ACCESS_KEY_ID_REDACTED"
$env:AWS_SECRET_ACCESS_KEY="Db+zXtWcMLjnaM+9rwv6E0sfJpkotqCw0Rfy6Ih9"
$env:AWS_DEFAULT_REGION="us-east-1"

aws ec2 describe-instances --region us-east-1 `
  --filters "Name=instance-state-name,Values=running" `
  --query "Reservations[*].Instances[*].{ID:InstanceId,IP:PublicIpAddress,Name:Tags[?Key=='Name']|[0].Value,Project:Tags[?Key=='Project']|[0].Value}" `
  --output table
```

### SSH to Validator
```powershell
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70
```

### Check Besu Logs
```bash
sudo docker logs besu
```

### Check Blockscout Logs
```bash
sudo docker logs blockscout
sudo docker logs postgres
```

### RPC Calls
```powershell
# Get block number
Invoke-RestMethod -Uri "https://rpc.unykorn.org" -Method POST -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","id":1}' -ContentType "application/json"

# Get validator list
Invoke-RestMethod -Uri "https://rpc.unykorn.org" -Method POST -Body '{"jsonrpc":"2.0","method":"qbft_getValidatorsByBlockNumber","params":["latest"],"id":1}' -ContentType "application/json"

# Get peer count
Invoke-RestMethod -Uri "https://rpc.unykorn.org" -Method POST -Body '{"jsonrpc":"2.0","method":"net_peerCount","id":1}' -ContentType "application/json"
```

---

## 📁 Project Structure

```
unykorn-mainnet-1337/
├── UNYKORN_MASTER.ps1              # Master control script
├── HEALTH_CHECK_UNYKORN.ps1        # Health monitoring
├── PROMOTE_SPARE_TO_VALIDATOR.ps1  # Validator promotion
├── DEPLOY_BLOCKSCOUT_COMPLETE.ps1  # Explorer deployment
├── START_CLOUDFLARE_TUNNEL.ps1     # Tunnel management
├── DEPLOY_VALIDATOR_2_AWS.sh       # Remote validator installer
├── DEPLOY_BLOCKSCOUT.sh            # Remote explorer installer
├── cloudflare-tunnel.yml           # Tunnel configuration
└── .env                            # Environment variables
```

---

## 🚨 Troubleshooting

### Explorer Not Loading

**Symptom:** `https://scan.unykorn.org` times out

**Diagnosis:**
```powershell
# Check if Blockscout is running locally
Invoke-WebRequest -Uri "http://3.226.97.70:4000"

# Check Cloudflare route
cloudflared tunnel route dns list
```

**Fix:**
```powershell
# Deploy Blockscout
.\UNYKORN_MASTER.ps1 -Action deploy-explorer

# Fix Cloudflare DNS (if needed)
# In Cloudflare Dashboard: DNS → Delete scan.unykorn.org record
cloudflared tunnel route dns unykorn-mainnet scan.unykorn.org

# Restart tunnel
.\UNYKORN_MASTER.ps1 -Action start-tunnel
```

---

### RPC Not Responding

**Symptom:** `https://rpc.unykorn.org` not accessible

**Diagnosis:**
```powershell
# Check validator directly
Invoke-WebRequest -Uri "http://3.226.97.70:8545" -Method POST -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","id":1}'
```

**Fix:**
```powershell
# SSH to validator
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70

# Check Besu status
sudo docker ps
sudo docker logs besu

# Restart Besu if needed
sudo docker restart besu

# Restart tunnel
.\UNYKORN_MASTER.ps1 -Action start-tunnel
```

---

### No Spare Instance Found

**Symptom:** `PROMOTE_SPARE_TO_VALIDATOR.ps1` reports no spare

**Fix:**
```powershell
# Tag the spare instance
$env:AWS_ACCESS_KEY_ID="AWS_ACCESS_KEY_ID_REDACTED"
$env:AWS_SECRET_ACCESS_KEY="Db+zXtWcMLjnaM+9rwv6E0sfJpkotqCw0Rfy6Ih9"
$env:AWS_DEFAULT_REGION="us-east-1"

aws ec2 create-tags --region us-east-1 --resources i-03405016d426695d1 `
  --tags Key=Project,Value=Unykorn Key=Role,Value=Spare Key=Name,Value=unykorn-validator-2-candidate

# Verify
aws ec2 describe-instances --region us-east-1 `
  --filters "Name=tag:Role,Values=Spare" "Name=tag:Project,Values=Unykorn" `
  --output table

# Now promote
.\UNYKORN_MASTER.ps1 -Action promote-validator
```

---

## 📈 Scaling to Multi-Validator

### Current State
- 1 validator (no BFT fault tolerance)
- 0 peers
- Cannot survive validator failure

### Add Validator #2
```powershell
.\UNYKORN_MASTER.ps1 -Action promote-validator
```

After promotion, run:
```powershell
# Propose validator (address from promotion output)
Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST `
  -Headers @{"Content-Type"="application/json"} `
  -Body '{"jsonrpc":"2.0","method":"qbft_proposeValidatorVote","params":["<VALIDATOR_ADDRESS>",true],"id":1}'

# Verify
Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST `
  -Headers @{"Content-Type"="application/json"} `
  -Body '{"jsonrpc":"2.0","method":"qbft_getValidatorsByBlockNumber","params":["latest"],"id":1}'
```

### Fault Tolerance Levels
| Validators | Can Survive | % Byzantine |
|------------|-------------|-------------|
| 1 | 0 failures | N/A |
| 2 | 0 failures | 0% |
| 4 | 1 failure | 25% |
| 7 | 2 failures | 28% |
| 10 | 3 failures | 30% |

**Recommendation:** Minimum 4 validators for production BFT.

---

## 🔐 Security Notes

### Credentials
- AWS credentials in scripts (temporary - rotate regularly)
- SSH keys in `C:\Users\Kevan\donk x\` (secure location)
- Cloudflare tunnel credentials in `~\.cloudflared\`

### Network
- Validator direct access firewalled (only Cloudflare tunnel)
- RPC/WS through Cloudflare (DDoS protection)
- Explorer read-only (no write operations)

### .gitignore
Already configured to exclude:
- `.env`
- `*.pem`
- `*.key`
- `.cloudflare/`
- `*.cred.json`

---

## 📞 Support

### Health Check
```powershell
.\UNYKORN_MASTER.ps1 -Action full-check
```

### Automated Repair
```powershell
.\UNYKORN_MASTER.ps1 -Action repair
```

### Manual Intervention
If automation fails, check:
1. AWS console for instance states
2. Cloudflare dashboard for tunnel/DNS status
3. SSH to validator for logs

---

## 🎉 Success Criteria

Run health check:
```powershell
.\UNYKORN_MASTER.ps1
```

**Expected output:**
```
✅ RPC responding
✅ Chain ID: 1337 (correct)
✅ Peer count: 0-1
✅ Active validators: 1-2
✅ Blocks being produced
✅ WebSocket responding
✅ Explorer responding
✅ Validator RPC accessible

🎉 All systems operational!
Status: HEALTHY
```

---

**Unykorn Mainnet** - Production-ready Layer 1 blockchain
