# 🚀 Unykorn L1 - Quick Deployment Guide

## Current Infrastructure Status

### ✅ RUNNING
- **Main Validator Cluster**: `3.226.97.70` (i-0e2a5f8e56fdaa318)
  - 4 validators (validator-0, 1, 2, 3)
  - 1 sentry node (port 8545 RPC)
  - Blockscout explorer (scan.unykorn.org)
  
### 🔴 STOPPED  
- **Spare Instance**: `44.198.125.22` (i-0a85c20a1e3eedc37)
  - Type: t3.large
  - AZ: us-east-1a
  - **NEEDS TO BE STARTED**

---

## 📋 Step-by-Step Deployment

### **Option A: Start Instance + Deploy Validators (Recommended)**

#### 1. Start Instance in AWS Console
```
1. Go to: https://console.aws.amazon.com/ec2
2. Navigate to: EC2 → Instances
3. Find: "unykorn L1" (i-0a85c20a1e3eedc37)
4. Select checkbox → Actions → Instance State → Start
5. Wait for: Status checks = "2/2 checks passed" (~2-3 minutes)
```

#### 2. Verify Instance is Running
```powershell
# Test connectivity
ssh -o ConnectTimeout=10 -i "C:\Users\Kevan\donk x\donkx-prod.pem" ubuntu@44.198.125.22 "uptime"
```

Expected output: `uptime` command showing server has been up

#### 3. Deploy Validators
```powershell
.\DEPLOY_VALIDATORS_SIMPLE.ps1
```

**What this does:**
- Copies genesis from main validator
- Installs Docker on spare instance
- Deploys 2 additional validators
- Connects them to mainnet cluster

**Time:** ~3 minutes

---

### **Option B: Manual Deployment (If Script Fails)**

#### 1. Start instance (same as Option A step 1)

#### 2. SSH into the instance
```powershell
ssh -i "C:\Users\Kevan\donk x\donkx-prod.pem" ubuntu@44.198.125.22
```

#### 3. Copy and paste this deployment script:
```bash
# Install Docker
sudo apt-get update -qq
sudo apt-get install -y docker.io docker-compose-v2

# Create directory
mkdir -p ~/unykorn-validators
cd ~/unykorn-validators

# Copy genesis from main validator (you'll need to SCP this first)
# From your Windows machine, run:
# scp -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70:/home/ubuntu/genesis-final.json genesis-final.json
# Then upload to spare:
# scp -i "C:\Users\Kevan\donk x\donkx-prod.pem" genesis-final.json ubuntu@44.198.125.22:~/unykorn-validators/

# Create docker-compose.yml
cat > docker-compose.yml << 'EOF'
version: '3.8'

services:
  validator-5:
    container_name: unykorn-validator-5
    image: hyperledger/besu:24.1
    restart: unless-stopped
    environment:
      - JAVA_OPTS=-Xms2g -Xmx2g
    command:
      - --data-path=/data
      - --genesis-file=/genesis/genesis-final.json
      - --bootnodes=enode://c1aae8e2fb5c9b4c3e5f3e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e@3.226.97.70:30303
      - --p2p-enabled=true
      - --p2p-port=30303
      - --rpc-http-enabled=false
      - --host-allowlist=*
      - --min-gas-price=0
      - --network-id=1337
      - --logging=INFO
    volumes:
      - ./genesis-final.json:/genesis/genesis-final.json:ro
      - validator-5-data:/data
    ports:
      - "30303:30303/tcp"
      - "30303:30303/udp"

  validator-6:
    container_name: unykorn-validator-6
    image: hyperledger/besu:24.1
    restart: unless-stopped
    environment:
      - JAVA_OPTS=-Xms2g -Xmx2g
    command:
      - --data-path=/data
      - --genesis-file=/genesis/genesis-final.json
      - --bootnodes=enode://c1aae8e2fb5c9b4c3e5f3e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e@3.226.97.70:30303
      - --p2p-enabled=true
      - --p2p-port=30304
      - --rpc-http-enabled=false
      - --host-allowlist=*
      - --min-gas-price=0
      - --network-id=1337
      - --logging=INFO
    volumes:
      - ./genesis-final.json:/genesis/genesis-final.json:ro
      - validator-6-data:/data
    ports:
      - "30304:30304/tcp"
      - "30304:30304/udp"

volumes:
  validator-5-data:
  validator-6-data:
EOF

# Start validators
docker compose up -d

# Check status
docker compose ps
docker logs unykorn-validator-5 --tail 50
```

---

## 🔍 Verification Commands

### Check all validators across both instances:

```powershell
# Main cluster (3.226.97.70)
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "sudo docker ps --filter 'name=unykorn' --format 'table {{.Names}}\t{{.Status}}'"

# Spare instance (44.198.125.22) - only works if instance is running
ssh -i "C:\Users\Kevan\donk x\donkx-prod.pem" ubuntu@44.198.125.22 "docker compose -f ~/unykorn-validators/docker-compose.yml ps"
```

### Check block sync:
```powershell
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "curl -s -X POST -H 'Content-Type: application/json' --data '{\"jsonrpc\":\"2.0\",\"method\":\"eth_blockNumber\",\"params\":[],\"id\":1}' http://localhost:8545"
```

### View explorer:
```
https://scan.unykorn.org/blocks
```

---

## ⚠️ Important Notes

1. **Instance Must Be Started First** - The spare instance (i-0a85c20a1e3eedc37) is currently STOPPED
   
2. **Security Groups** - Ensure port 30303-30304 are open for P2P between instances

3. **Genesis File** - Both instances MUST use identical `genesis-final.json`

4. **Bootnode** - All validators use `3.226.97.70:30303` as bootnode

---

## 🎯 Current System Architecture

```
┌─────────────────────────────────────────────────────────┐
│ CloudFlare                                              │
│ ├── rpc.unykorn.org → 3.226.97.70:8545                 │
│ └── scan.unykorn.org → 3.226.97.70:80 (Blockscout)     │
└─────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────┐
│ Instance: i-0e2a5f8e56fdaa318 (3.226.97.70)           │
│ ├── unykorn-validator-0, 1, 2, 3                       │
│ ├── unykorn-sentry-0 (RPC: 8545)                       │
│ └── Blockscout (frontend, backend, DB, Redis)          │
└─────────────────────────────────────────────────────────┘
                            ↓ P2P: 30303
┌─────────────────────────────────────────────────────────┐
│ Instance: i-0a85c20a1e3eedc37 (44.198.125.22) [STOPPED]│
│ ├── unykorn-validator-5 (will deploy)                  │
│ └── unykorn-validator-6 (will deploy)                  │
└─────────────────────────────────────────────────────────┘
```

---

## 🆘 Troubleshooting

### "Connection timed out" when SSH to 44.198.125.22
→ **Instance is stopped** - Start it in AWS Console first

### "AWS was not able to validate credentials"
→ **IAM permissions missing** - Start instance manually in console

### Validators not syncing
→ Check genesis matches: `sha256sum genesis-final.json` on both instances

### Can't connect to RPC port 8545
→ **Port is firewalled from internet** - This is intentional. Use SSH tunnel or Cloudflare

---

## ✅ Success Criteria

When everything is working, you should see:

1. **6 validators running** (4 on main + 2 on spare)
2. **Explorer indexing blocks** at `https://scan.unykorn.org`
3. **All validators peered** (check logs for "peer count")
4. **Block numbers increasing** on RPC queries

---

## 📞 Quick Commands Reference

```powershell
# Start instance
# (AWS Console → EC2 → Select i-0a85c20a1e3eedc37 → Start)

# Deploy validators
.\DEPLOY_VALIDATORS_SIMPLE.ps1

# Check main cluster
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "sudo docker ps | grep unykorn"

# Check spare instance
ssh -i "C:\Users\Kevan\donk x\donkx-prod.pem" ubuntu@44.198.125.22 "docker ps"

# View logs
ssh -i "C:\Users\Kevan\donk x\donkx-prod.pem" ubuntu@44.198.125.22 "docker logs unykorn-validator-5 -f"

# Restart validator
ssh -i "C:\Users\Kevan\donk x\donkx-prod.pem" ubuntu@44.198.125.22 "cd ~/unykorn-validators && docker compose restart validator-5"
```

---

**Ready?** → Start the instance in AWS Console, then run `.\DEPLOY_VALIDATORS_SIMPLE.ps1`
