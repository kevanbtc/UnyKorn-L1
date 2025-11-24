# UNYKORN MAINNET - COMMAND CHEATSHEET

## Current Status (as of health check)
- ✅ RPC: Block 16505
- ✅ Chain ID: 1337
- ✅ Peers: 0 (single validator)
- ❌ Validator list (qbft call failing)
- ❌ Block production stalled
- ❌ WebSocket not responding
- ❌ Explorer not responding
- ✅ Validator host accessible

## Quick Commands

### Check Health
```powershell
cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337
.\UNYKORN_MASTER.ps1
```

### Start Cloudflare Tunnel
```powershell
cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337
$env:PATH += ";$env:USERPROFILE"
.\START_CLOUDFLARE_TUNNEL.ps1
```

### SSH to Validator
```powershell
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70
```

### Check Besu Status (on validator)
```bash
sudo docker ps
sudo docker logs besu
sudo docker restart besu
```

### Manual Blockscout Deployment (on validator)
```bash
cd ~
# Create deployment script if needed
sudo bash DEPLOY_BLOCKSCOUT.sh
```

### Test RPC
```powershell
# Block number
Invoke-RestMethod -Uri "https://rpc.unykorn.org" -Method POST -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","id":1}' -ContentType "application/json"

# Direct to validator
Invoke-RestMethod -Uri "http://3.226.97.70:8545" -Method POST -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","id":1}' -ContentType "application/json"
```

### AWS Instance Management
```powershell
# Set credentials
$env:AWS_ACCESS_KEY_ID="AWS_ACCESS_KEY_ID_REDACTED"
$env:AWS_SECRET_ACCESS_KEY="Db+zXtWcMLjnaM+9rwv6E0sfJpkotqCw0Rfy6Ih9"
$env:AWS_DEFAULT_REGION="us-east-1"

# List running instances
aws ec2 describe-instances --region us-east-1 --filters "Name=instance-state-name,Values=running" --query "Reservations[*].Instances[*].{ID:InstanceId,IP:PublicIpAddress,Name:Tags[?Key=='Name']|[0].Value}" --output table

# Check spare
aws ec2 describe-instances --region us-east-1 --filters "Name=tag:Role,Values=Spare" "Name=tag:Project,Values=Unykorn" --output table
```

### Cloudflare Tunnel Management
```powershell
$env:PATH += ";$env:USERPROFILE"

# List tunnels
cloudflared tunnel list

# List DNS routes
cloudflared tunnel route dns list

# Add route (if needed)
cloudflared tunnel route dns unykorn-mainnet scan.unykorn.org
```

## Immediate Action Items

1. **Fix Block Production**: Check why blocks stopped
   ```powershell
   ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70
   sudo docker logs besu --tail 100
   ```

2. **Start Tunnel**: Get public endpoints working
   ```powershell
   cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337
   $env:PATH += ";$env:USERPROFILE"
   .\START_CLOUDFLARE_TUNNEL.ps1
   ```

3. **Deploy Explorer**: Once blocks are producing
   ```bash
   # On validator
   sudo bash DEPLOY_BLOCKSCOUT.sh
   ```

## Infrastructure
- **Validator #1**: 3.226.97.70 (running)
- **Spare**: i-03405016d426695d1 (stopped, tagged)
- **Tunnel ID**: ebf4d258-771e-4c6c-af84-b96dadb79f32

## Public URLs
- RPC: https://rpc.unykorn.org
- WS: https://ws.unykorn.org
- Explorer: https://scan.unykorn.org
