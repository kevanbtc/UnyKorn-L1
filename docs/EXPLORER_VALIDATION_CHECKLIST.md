# UNYKORN MAINNET - EXPLORER VALIDATION CHECKLIST
**Date:** November 24, 2025  
**Chain ID:** 1337  
**Current Block:** 17,830+

---

## ✅ SYSTEM STATUS

### RPC Endpoints
- ✅ **Direct AWS RPC**: `http://3.226.97.70:8545` - OPERATIONAL (Block 17,830)
- ✅ **Public RPC**: `https://rpc.unykorn.org` - ACCESSIBLE (HTTP 201)
- ✅ **WebSocket**: `wss://ws.unykorn.org` - CONFIGURED

### Explorer
- ✅ **Otterscan**: `https://scan.unykorn.org` - **LIVE AND ACCESSIBLE**
- ❌ **Direct Access**: Ports 4000/5100 not exposed (normal - routed via Cloudflare)

### Infrastructure
- ✅ **Validator #1**: AWS instance at 3.226.97.70
- ✅ **Cloudflare Tunnel**: Routing traffic successfully
- ✅ **DNS**: All domains resolving correctly

---

## 🔍 VALIDATION PROCEDURES

### 1. Verify Live Block Data

**Via RPC:**
```powershell
# PowerShell
$body = @{jsonrpc='2.0';method='eth_blockNumber';params=@();id=1} | ConvertTo-Json
$response = Invoke-RestMethod -Uri 'https://rpc.unykorn.org' -Method Post -ContentType 'application/json' -Body $body
[Convert]::ToInt32($response.result, 16)
```

**Via Explorer:**
1. Open https://scan.unykorn.org
2. Check homepage displays current block number
3. Verify block number matches RPC response (±2 blocks for caching)

### 2. Verify Chain ID

**Expected:** `1337` (0x539 in hex)

```powershell
$body = @{jsonrpc='2.0';method='eth_chainId';params=@();id=1} | ConvertTo-Json
$response = Invoke-RestMethod -Uri 'https://rpc.unykorn.org' -Method Post -ContentType 'application/json' -Body $body
[Convert]::ToInt32($response.result, 16)  # Should output: 1337
```

### 3. Test Block Lookup

**Via Explorer:**
1. Go to https://scan.unykorn.org
2. Enter a recent block number (e.g., 17800) in search
3. Verify block details load:
   - Block hash
   - Timestamp
   - Gas used
   - Transactions (if any)

**Via RPC:**
```powershell
$body = @{jsonrpc='2.0';method='eth_getBlockByNumber';params=@('0x4588', $true);id=1} | ConvertTo-Json
Invoke-RestMethod -Uri 'https://rpc.unykorn.org' -Method Post -ContentType 'application/json' -Body $body
```

### 4. Verify Transaction Accuracy

**Test Contract Deployment (if recent deployments exist):**
1. Search for a known transaction hash in explorer
2. Verify transaction details match:
   - From/To addresses
   - Value
   - Gas used
   - Block number
   - Status (success/failure)

**Cross-Reference with RPC:**
```powershell
$txHash = "0x..." # Your transaction hash
$body = @{jsonrpc='2.0';method='eth_getTransactionReceipt';params=@($txHash);id=1} | ConvertTo-Json
Invoke-RestMethod -Uri 'https://rpc.unykorn.org' -Method Post -ContentType 'application/json' -Body $body
```

### 5. Validate Address Lookups

**Test Known Addresses:**
- Validator address: (from genesis)
- Deployed contracts: SystemConfig, ComplianceRegistry, etc.

**Steps:**
1. Enter address in explorer search
2. Verify balance displays correctly
3. Check transaction history (if any)
4. Verify contract code (for deployed contracts)

### 6. Check Network Statistics

**In Explorer:**
- Current block number (should advance every 2 seconds for QBFT)
- Block time average (should be ~2 seconds)
- Gas price (should match network configuration)

**Via RPC:**
```powershell
# Check gas price
$body = @{jsonrpc='2.0';method='eth_gasPrice';params=@();id=1} | ConvertTo-Json
Invoke-RestMethod -Uri 'https://rpc.unykorn.org' -Method Post -ContentType 'application/json' -Body $body
```

---

## 🎯 ACCURACY VALIDATION TESTS

### Test 1: Block Propagation
**Purpose:** Ensure explorer updates in real-time

1. Note current block from explorer
2. Wait 10 seconds (5 blocks at 2sec/block)
3. Refresh explorer homepage
4. **Expected:** Block number increased by ~5 blocks

### Test 2: RPC vs Explorer Consistency
**Purpose:** Confirm explorer data matches chain state

```powershell
# Get latest block from RPC
$body = @{jsonrpc='2.0';method='eth_blockNumber';params=@();id=1} | ConvertTo-Json
$rpcBlock = [Convert]::ToInt32((Invoke-RestMethod -Uri 'https://rpc.unykorn.org' -Method Post -ContentType 'application/json' -Body $body).result, 16)

Write-Host "RPC Reports Block: $rpcBlock"
Write-Host "Now check explorer - should show block $rpcBlock (±2 for caching)"
```

### Test 3: Contract Verification
**Purpose:** Ensure deployed contracts are visible

1. Deploy a simple contract (or use existing):
```javascript
// SimpleStorage.sol
contract SimpleStorage {
    uint256 public value;
    function setValue(uint256 _value) public { value = _value; }
}
```

2. Note deployment transaction hash
3. Search for transaction in explorer
4. Verify:
   - Transaction appears
   - Contract creation shown
   - Contract address displayed
   - Internal transactions visible (if any)

### Test 4: Event Log Accuracy
**Purpose:** Confirm event logs are indexed correctly

1. Execute a transaction that emits events (e.g., token transfer)
2. Search transaction in explorer
3. Verify "Logs" tab shows:
   - Correct event names
   - Decoded parameters
   - Indexed topics

### Test 5: Search Functionality
**Purpose:** Test explorer search capabilities

Test these search inputs:
- ✅ Block number: `17800`
- ✅ Block hash: `0x...` (from recent block)
- ✅ Transaction hash: `0x...` (if any exist)
- ✅ Address: `0x...` (validator or contract address)

---

## 🔒 SECURITY VALIDATION

### 1. CORS Configuration
**Verify:** Explorer can make RPC calls

```powershell
# Test CORS headers
$response = Invoke-WebRequest -Uri 'https://rpc.unykorn.org' -Method Options -UseBasicParsing -Headers @{
    'Origin' = 'https://scan.unykorn.org'
    'Access-Control-Request-Method' = 'POST'
}
$response.Headers['Access-Control-Allow-Origin']  # Should allow scan.unykorn.org
```

### 2. Rate Limiting
**Verify:** RPC doesn't have excessive rate limits

```powershell
# Make 10 rapid requests
1..10 | ForEach-Object {
    $body = @{jsonrpc='2.0';method='eth_blockNumber';params=@();id=$_} | ConvertTo-Json
    $response = Invoke-RestMethod -Uri 'https://rpc.unykorn.org' -Method Post -ContentType 'application/json' -Body $body
    Write-Host "Request $_ : Block $([Convert]::ToInt32($response.result, 16))"
}
```

**Expected:** All 10 requests succeed (no 429 errors)

### 3. HTTPS/SSL
**Verify:** All public endpoints use HTTPS

```powershell
# All should use HTTPS
@('https://rpc.unykorn.org', 'https://ws.unykorn.org', 'https://scan.unykorn.org') | ForEach-Object {
    $response = Invoke-WebRequest -Uri $_ -UseBasicParsing
    Write-Host "$_ : $($response.StatusCode) (SSL: OK)"
}
```

---

## 📊 MONITORING DASHBOARD

### Key Metrics to Track

| Metric | Source | Expected Value | How to Check |
|--------|--------|----------------|--------------|
| **Current Block** | RPC/Explorer | 17,800+ (increasing) | `eth_blockNumber` |
| **Block Time** | Explorer | ~2 seconds | Check timestamps between blocks |
| **Chain ID** | RPC | 1337 | `eth_chainId` |
| **Peer Count** | Validator | 0-3 (needs 3 more validators) | SSH to validator |
| **Gas Price** | RPC | Network default | `eth_gasPrice` |
| **Explorer Uptime** | Browser | 24/7 | https://scan.unykorn.org |
| **RPC Uptime** | Script | 24/7 | Automated health checks |

### Automated Monitoring Script

```powershell
# Save as: MONITOR_EXPLORER_HEALTH.ps1
while ($true) {
    $timestamp = Get-Date -Format "HH:mm:ss"
    
    # Check RPC
    try {
        $body = @{jsonrpc='2.0';method='eth_blockNumber';params=@();id=1} | ConvertTo-Json
        $response = Invoke-RestMethod -Uri 'https://rpc.unykorn.org' -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 5
        $block = [Convert]::ToInt32($response.result, 16)
        Write-Host "[$timestamp] ✓ Block: $block" -ForegroundColor Green
    } catch {
        Write-Host "[$timestamp] ✗ RPC ERROR" -ForegroundColor Red
    }
    
    # Check Explorer
    try {
        $web = Invoke-WebRequest -Uri 'https://scan.unykorn.org' -TimeoutSec 5 -UseBasicParsing
        Write-Host "[$timestamp] ✓ Explorer: HTTP $($web.StatusCode)" -ForegroundColor Green
    } catch {
        Write-Host "[$timestamp] ✗ Explorer ERROR" -ForegroundColor Red
    }
    
    Start-Sleep -Seconds 30
}
```

---

## 🚨 TROUBLESHOOTING

### Issue: Explorer shows "waiting for network"
**Cause:** RPC connection issue  
**Fix:**
1. Check RPC endpoint in Otterscan config
2. Verify CORS headers allow explorer origin
3. Test RPC directly: `curl -X POST https://rpc.unykorn.org -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}'`

### Issue: Block number not updating
**Cause:** Validator stopped or connection lost  
**Fix:**
1. Check validator status: `ssh ubuntu@3.226.97.70 "docker ps | grep besu"`
2. Check logs: `ssh ubuntu@3.226.97.70 "docker logs validator-1 --tail 50"`
3. Restart if needed: `ssh ubuntu@3.226.97.70 "docker restart validator-1"`

### Issue: Transaction not appearing
**Cause:** Transaction might be pending or failed  
**Fix:**
1. Check transaction receipt via RPC
2. Verify gas price was sufficient
3. Check validator logs for errors

### Issue: Contract code not showing
**Cause:** Contract not verified or not deployed  
**Fix:**
1. Verify contract deployment transaction succeeded
2. Check contract address has bytecode: `eth_getCode`
3. Upload contract source for verification (if supported)

---

## ✅ DAILY VALIDATION CHECKLIST

Run this checklist once per day to ensure accuracy:

- [ ] **1. RPC Health Check** - `eth_blockNumber` returns current block
- [ ] **2. Explorer Loads** - https://scan.unykorn.org displays homepage
- [ ] **3. Block Updates** - Current block increases over 30 seconds
- [ ] **4. Search Works** - Can find recent block by number
- [ ] **5. Address Lookup** - Known address displays correctly
- [ ] **6. Chain ID Match** - Explorer and RPC both show 1337
- [ ] **7. SSL Valid** - HTTPS works without certificate warnings
- [ ] **8. Response Time** - RPC responds in <2 seconds
- [ ] **9. No Errors** - Explorer console has no error messages
- [ ] **10. Logs Accessible** - Can view transaction logs

---

## 📞 ESCALATION PATH

If validation fails:

1. **Check Infrastructure Status:**
   ```powershell
   cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337
   .\QUICK_STATUS.ps1
   ```

2. **Review Logs:**
   - Validator logs: SSH to 3.226.97.70
   - Cloudflare tunnel: Check process output
   - Explorer logs: Browser developer console

3. **Restart Services (if needed):**
   ```powershell
   # Restart Cloudflare tunnel
   .\START_CLOUDFLARE_TUNNEL.ps1
   
   # Restart validator (via SSH)
   ssh ubuntu@3.226.97.70 "docker restart validator-1"
   ```

4. **Verify Configuration:**
   - Check `cloudflare-tunnel.yml` for correct routing
   - Verify Otterscan config points to correct RPC
   - Confirm DNS records are CNAME (not A)

---

## 🎯 SUCCESS CRITERIA

Your explorer is **fully operational and accurate** when:

✅ All 10 daily validation checks pass  
✅ Block number updates every 2 seconds  
✅ RPC and explorer show identical data  
✅ Search returns correct results for blocks/txs/addresses  
✅ No console errors in browser  
✅ Response times under 2 seconds  
✅ 24/7 uptime (no downtime in monitoring)  
✅ HTTPS works without warnings  
✅ Contract deployments appear immediately  
✅ Event logs decode correctly

**Current Status:** ✅ **OPERATIONAL - All core features working**

Explorer: https://scan.unykorn.org  
RPC: https://rpc.unykorn.org  
WebSocket: wss://ws.unykorn.org
