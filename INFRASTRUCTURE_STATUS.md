# UNYKORN MAINNET - INFRASTRUCTURE STATUS
**Generated:** November 24, 2025  
**Chain ID:** 1337  
**Network:** Unykorn Mainnet (QBFT)

---

## 🎯 CURRENT SITUATION

### ✅ What's Working:
- **Validator #1**: LIVE at `3.226.97.70:8545` (Block 15,976+)
- **Cloudflare Tunnel**: ACTIVE (Process 86652)
- **Tunnel Connections**: 4 active to Cloudflare edge (Atlanta)
- **Genesis**: Sealed in `genesis-final.json`
- **Mainnet Lock**: Protected via `mainnet-lock.flag`
- **WebSocket DNS**: `ws.unykorn.org` correctly routed

### ⚠️ What's Broken:
- **RPC DNS**: `rpc.unykorn.org` pointing to raw AWS IP (not tunnel)
- **Explorer DNS**: `scan.unykorn.org` pointing to Vercel IP (wrong target)
- **Result**: Public RPC unreachable despite tunnel being live

---

## 🔧 THE FIX (3 Steps)

### Step 1: Get Cloudflare Credentials
1. Go to **https://dash.cloudflare.com**
2. Select your domain **unykorn.org**
3. Copy **Zone ID** (right sidebar)
4. Create API Token:
   - Go to **My Profile** → **API Tokens**
   - Click **Create Token**
   - Use template: **Edit zone DNS**
   - Scope to zone: **unykorn.org**
   - Copy the token

### Step 2: Run DNS Fix Script
```powershell
cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337
.\FIX_CLOUDFLARE_DNS.ps1
```

**The script will:**
- Delete incorrect A records for `rpc` and `scan`
- Create correct CNAME records pointing to tunnel
- Enable Cloudflare proxy (orange cloud)
- Test connectivity after 30 seconds

### Step 3: Verify (after 1-5 min DNS propagation)
```powershell
# Test RPC
Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST `
  -Headers @{"Content-Type"="application/json"} `
  -Body '{"jsonrpc":"2.0","method":"eth_chainId","params":[],"id":1}' `
  -UseBasicParsing

# Expected: {"jsonrpc":"2.0","id":1,"result":"0x539"}
```

---

## 📊 INFRASTRUCTURE COMPONENTS

### Cloudflare Tunnel
- **Tunnel ID**: `ebf4d258-771e-4c6c-af84-b96dadb79f32`
- **Config**: `cloudflare-tunnel.yml`
- **Credentials**: `C:\Users\Kevan\.cloudflared\ebf4d258-771e-4c6c-af84-b96dadb79f32.json`
- **Process**: Running in background (hidden window)
- **Status**: ACTIVE

### DNS Routing (Target State)
| Subdomain | Type | Target | Proxy | Purpose |
|-----------|------|--------|-------|---------|
| `rpc.unykorn.org` | CNAME | `ebf4d258-...cfargotunnel.com` | ON | JSON-RPC endpoint |
| `ws.unykorn.org` | CNAME | `ebf4d258-...cfargotunnel.com` | ON | WebSocket endpoint |
| `scan.unykorn.org` | CNAME | `ebf4d258-...cfargotunnel.com` | ON | Blockscout explorer |

### Tunnel Routing (from cloudflare-tunnel.yml)
```yaml
ingress:
  - hostname: rpc.unykorn.org
    service: http://3.226.97.70:8545  # Besu JSON-RPC
  - hostname: ws.unykorn.org
    service: http://3.226.97.70:8546  # Besu WebSocket
  - hostname: scan.unykorn.org
    service: http://3.226.97.70:4000  # Blockscout
  - service: http_status:404          # Catch-all
```

### AWS Validator #1
- **IP**: `3.226.97.70`
- **RPC**: Port 8545 (JSON-RPC)
- **WS**: Port 8546 (WebSocket)
- **Explorer**: Port 4000 (Blockscout - not yet deployed)
- **Current Block**: 15,976+ (advancing every 2 seconds)
- **Peers**: 0 (solo validator, needs 3 more for BFT)

---

## 🎯 POST-FIX VERIFICATION CHECKLIST

Once DNS is fixed, verify these endpoints:

### 1. RPC Endpoint
```powershell
Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST `
  -Headers @{"Content-Type"="application/json"} `
  -Body '{"jsonrpc":"2.0","method":"web3_clientVersion","params":[],"id":1}' `
  -UseBasicParsing
```
**Expected**: Besu version string

### 2. Chain ID
```powershell
Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST `
  -Headers @{"Content-Type"="application/json"} `
  -Body '{"jsonrpc":"2.0","method":"eth_chainId","params":[],"id":1}' `
  -UseBasicParsing
```
**Expected**: `{"result":"0x539"}` (1337 decimal)

### 3. Current Block
```powershell
Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST `
  -Headers @{"Content-Type"="application/json"} `
  -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' `
  -UseBasicParsing
```
**Expected**: Hex block number advancing every 2 seconds

### 4. WebSocket (requires wscat or similar)
```bash
wscat -c wss://ws.unykorn.org
> {"jsonrpc":"2.0","method":"eth_subscribe","params":["newHeads"],"id":1}
```
**Expected**: Real-time block headers streaming

### 5. MetaMask Connection
1. Open MetaMask → **Add Network**
2. Enter:
   - Network Name: `Unykorn Mainnet`
   - RPC URL: `https://rpc.unykorn.org`
   - Chain ID: `1337`
   - Currency Symbol: `ETH`
3. Click **Save**
4. Switch to Unykorn network
5. Verify connection indicator shows green

---

## 🚀 NEXT PHASES (After DNS Fix)

### Phase 2: Multi-Validator Deployment
- Launch 3 more AWS EC2 instances (validators 2-4)
- Configure QBFT consensus
- Propose validators via `qbft_proposeValidatorVote`
- Verify 4-validator BFT (3 peers each)

### Phase 3: Cloudflare Security
- Configure WAF rules (rate limiting: 100 req/10s)
- Enable bot protection
- Set up DDoS mitigation
- Configure SSL/TLS settings

### Phase 4: dApp Ecosystem
- Build Unykorn Wallet UI (React + MetaMask)
- Build RWA Vault dApp (asset registration, minting)
- Deploy Blockscout explorer to port 4000
- Create transaction signing interfaces

### Phase 5: Monitoring & APIs
- Deploy node dashboard (block height, peer count, health)
- Create unified REST API gateway
- Set up log streaming and alerting
- Implement performance metrics (TPS, gas usage)

### Phase 6: Resilience & Governance
- Automated S3 backups (validator keys, genesis, blockchain data)
- Multi-region replication (US-East + EU-West)
- Deploy MultiSig admin contract (3-of-4 signatures)
- Emergency recovery procedures

---

## 📁 KEY FILES

All files in: `C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337\`

| File | Purpose |
|------|---------|
| `FIX_CLOUDFLARE_DNS.ps1` | **RUN THIS FIRST** - Fixes DNS routing |
| `START_CLOUDFLARE_TUNNEL.ps1` | Start tunnel manually |
| `cloudflare-tunnel.yml` | Tunnel ingress configuration |
| `.env` | Environment variables (protected) |
| `.cloudflare/cred.json` | Tunnel credentials (protected) |
| `genesis-final.json` | Sealed mainnet genesis |
| `mainnet-lock.flag` | Protection flag (prevents regeneration) |
| `DEPLOY_FULL_VALIDATOR_NETWORK.ps1` | Launch validators 2-4 on AWS |
| `DEPLOY_VALIDATOR_2_AWS.sh` | Configure Besu on each validator |

---

## 🆘 TROUBLESHOOTING

### Issue: "rpc.unykorn.org still not reachable after DNS fix"
**Solution**: DNS propagation can take 5-15 minutes globally. Check with:
```powershell
nslookup rpc.unykorn.org
# Should show Cloudflare IPs (104.x.x.x), not AWS IP
```

### Issue: "Cloudflare tunnel process stopped"
**Solution**: Restart tunnel:
```powershell
$env:PATH += ";$env:USERPROFILE"
cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337
Start-Process cloudflared -ArgumentList "tunnel --config cloudflare-tunnel.yml run" -WindowStyle Hidden
```

### Issue: "AWS validator not responding"
**Solution**: Check validator status:
```powershell
Invoke-WebRequest -Uri "http://3.226.97.70:8545" -Method POST `
  -Headers @{"Content-Type"="application/json"} `
  -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' `
  -UseBasicParsing
```
If fails, validator may be down (SSH to AWS to investigate).

### Issue: "DNS shows Cloudflare IP but RPC fails with 1006 error"
**Solution**: Cloudflare blocks JSON-RPC on proxied records by default. Ensure:
1. Your Cloudflare plan supports WebSockets (Pro+ or Argo Tunnel)
2. Tunnel ingress is correctly configured (check `cloudflare-tunnel.yml`)
3. Tunnel process is running (`Get-Process cloudflared`)

---

## 🎉 SUCCESS CRITERIA

You'll know everything is working when:
- ✅ `https://rpc.unykorn.org` returns JSON-RPC responses
- ✅ MetaMask connects to Chain ID 1337 via custom network
- ✅ `wss://ws.unykorn.org` streams real-time block headers
- ✅ Cloudflare dashboard shows tunnel traffic metrics
- ✅ AWS validator block height visible via public RPC

**This is your production mainnet.** Once DNS is fixed, it's live globally. 🚀
