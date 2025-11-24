# 🚀 Unykorn Mainnet - Quick Reference

## One-Line Commands

```powershell
# Health check
.\UNYKORN_MASTER.ps1

# Deploy explorer
.\UNYKORN_MASTER.ps1 -Action deploy-explorer

# Start tunnel
.\UNYKORN_MASTER.ps1 -Action start-tunnel

# Add validator
.\UNYKORN_MASTER.ps1 -Action promote-validator

# Full diagnostics
.\UNYKORN_MASTER.ps1 -Action full-check

# Auto-repair
.\UNYKORN_MASTER.ps1 -Action repair
```

## Public URLs

- **RPC**: `https://rpc.unykorn.org`
- **WebSocket**: `https://ws.unykorn.org`
- **Explorer**: `https://scan.unykorn.org`

## Current Infrastructure

- **Validator #1**: `3.226.97.70` (running)
- **Spare**: `i-03405016d426695d1` (tagged, ready)
- **Chain ID**: `1337`
- **Consensus**: QBFT

## Emergency Fixes

### Explorer Down
```powershell
.\UNYKORN_MASTER.ps1 -Action deploy-explorer
.\UNYKORN_MASTER.ps1 -Action start-tunnel
```

### RPC Down
```powershell
# Check validator
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70
sudo docker restart besu

# Restart tunnel
.\UNYKORN_MASTER.ps1 -Action start-tunnel
```

### Everything Broken
```powershell
.\UNYKORN_MASTER.ps1 -Action repair
```

## Essential RPC Calls

```powershell
# Block number
Invoke-RestMethod -Uri "https://rpc.unykorn.org" -Method POST -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","id":1}' -ContentType "application/json"

# Validators
Invoke-RestMethod -Uri "https://rpc.unykorn.org" -Method POST -Body '{"jsonrpc":"2.0","method":"qbft_getValidatorsByBlockNumber","params":["latest"],"id":1}' -ContentType "application/json"

# Peers
Invoke-RestMethod -Uri "https://rpc.unykorn.org" -Method POST -Body '{"jsonrpc":"2.0","method":"net_peerCount","id":1}' -ContentType "application/json"
```

## File Structure

```
UNYKORN_MASTER.ps1              ← Start here
├── HEALTH_CHECK_UNYKORN.ps1    ← Monitoring
├── PROMOTE_SPARE_TO_VALIDATOR.ps1
├── DEPLOY_BLOCKSCOUT_COMPLETE.ps1
└── START_CLOUDFLARE_TUNNEL.ps1
```

## Success = All Green

```
✅ RPC responding
✅ Chain ID: 1337
✅ Validators: 1+
✅ Blocks producing
✅ Explorer online
```

---

**Full guide**: See `INFRASTRUCTURE_GUIDE.md`
