# 🚀 Start UnyKorn Mainnet Validators

## Current Issue
The AWS instances are **running** but the **Besu validator containers are stopped**. This is why:
- ✅ Explorer works (Blockscout has cached data)
- ❌ RPC returns N/A (no live blockchain data)
- ❌ Dashboard metrics show N/A (can't query blockchain)

## Solution: Start the Validators

### Option 1: Via AWS Console (No SSH needed)

1. **Go to EC2 Console**: https://console.aws.amazon.com/ec2/
2. **Select Instance**: `i-0e2a5f8e56fdaa318` (UnyKorn L1 - 13.221.200.106)
3. **Click Actions** → **Monitor and troubleshoot** → **Get System Log**
4. Check if validators crashed or failed to start

Then try **User Data** approach:
5. **Stop the instance** (Actions → Instance State → Stop)
6. **Actions** → **Instance Settings** → **Edit User Data**
7. Paste this script:

```bash
#!/bin/bash
cd /home/ubuntu/unykorn-mainnet-1337
docker-compose -f docker-compose-mainnet.yml up -d
```

8. **Start the instance** again
9. Wait 5 minutes for validators to sync

### Option 2: Via AWS Systems Manager (If SSM installed)

```bash
# Install SSM agent first (if not installed)
aws ssm send-command \
  --instance-ids "i-0e2a5f8e56fdaa318" \
  --document-name "AWS-RunShellScript" \
  --parameters 'commands=["cd /home/ubuntu && docker ps -a"]'

# Start validators
aws ssm send-command \
  --instance-ids "i-0e2a5f8e56fdaa318" \
  --document-name "AWS-RunShellScript" \
  --parameters 'commands=["cd /home/ubuntu/unykorn-mainnet-1337 && docker-compose -f docker-compose-mainnet.yml up -d"]'
```

### Option 3: Fix SSH Keys

The correct SSH key for the instances:
- Instance `i-0a85c20a1e3eedc37`: uses key **donkx-prod**
- Instance `i-0e2a5f8e56fdaa318`: uses key **donkx-fastrun**

If you have these keys:
```bash
# Test connection
ssh -i ~/.ssh/donkx-fastrun.pem ubuntu@13.221.200.106

# Start validators on recovery instance
cd unykorn-mainnet-1337
docker-compose -f docker-compose-mainnet.yml up -d

# Check validator status
docker ps | grep besu
docker logs unykorn-mainnet-validator1

# Test RPC
curl -X POST -H "Content-Type: application/json" \
  --data '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' \
  http://localhost:8545
```

## What Will Work Once Validators Start

✅ **RPC Endpoint**: https://rpc.unykorn.org  
✅ **WebSocket**: wss://ws.unykorn.org  
✅ **Dashboard Metrics**: Live block height, gas price, validator count  
✅ **Wallet Connections**: MetaMask, Rabby, etc.  
✅ **Transaction Broadcasting**: Fully functional  

## Verification Commands

Once validators are running:
```bash
# Check block height
curl -X POST https://rpc.unykorn.org \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}'

# Check validator count
curl -X POST https://rpc.unykorn.org \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_getBlockByNumber","params":["latest",false],"id":1}'

# Check network status
docker exec unykorn-mainnet-validator1 curl -s http://localhost:9545/metrics | grep besu_blockchain
```

## Temporary Workaround

Until validators are started, you can:
1. **Show static data** in the dashboard (already done)
2. **Display "Network Starting"** message (update dashboard)
3. **Use cached explorer data** (Blockscout still works!)

The dashboard is **complete and functional** - it just needs the RPC endpoint to show live data.
