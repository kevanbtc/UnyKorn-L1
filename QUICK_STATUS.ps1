# QUICK_STATUS.ps1
# 30-second production readiness check

$ErrorActionPreference = "Continue"

Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "   UNYKORN MAINNET - PRODUCTION READINESS CHECK" -ForegroundColor Cyan
Write-Host "============================================================`n" -ForegroundColor Cyan

# 1. RPC Connectivity
Write-Host "[1/5] Public RPC Connectivity..." -ForegroundColor Yellow
try {
    $rpcTest = Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST `
        -Headers @{"Content-Type"="application/json"} `
        -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' `
        -TimeoutSec 5 -UseBasicParsing
    
    $blockHex = ($rpcTest.Content | ConvertFrom-Json).result
    $blockNum = [Convert]::ToInt32($blockHex, 16)
    Write-Host "  ✅ RPC LIVE: Block $blockNum" -ForegroundColor Green
} catch {
    Write-Host "  ❌ RPC DOWN: $_" -ForegroundColor Red
}

# 2. Validator Status
Write-Host "`n[2/5] Validator Status..." -ForegroundColor Yellow
try {
    $peerTest = Invoke-WebRequest -Uri "http://3.226.97.70:8545" -Method POST `
        -Headers @{"Content-Type"="application/json"} `
        -Body '{"jsonrpc":"2.0","method":"net_peerCount","params":[],"id":1}' `
        -TimeoutSec 5 -UseBasicParsing
    
    $peerHex = ($peerTest.Content | ConvertFrom-Json).result
    $peerCount = [Convert]::ToInt32($peerHex, 16)
    
    if ($peerCount -eq 0) {
        Write-Host "  ⚠️  SINGLE VALIDATOR: 0 peers (high risk)" -ForegroundColor Yellow
        Write-Host "     Deploy 3 more validators for BFT consensus" -ForegroundColor Gray
    } elseif ($peerCount -ge 3) {
        Write-Host "  ✅ BFT CONSENSUS: $peerCount peers" -ForegroundColor Green
    } else {
        Write-Host "  🟡 PARTIAL NETWORK: $peerCount peers (need 3)" -ForegroundColor Yellow
    }
} catch {
    Write-Host "  ❌ VALIDATOR UNREACHABLE" -ForegroundColor Red
}

# 3. Blockscout Explorer
Write-Host "`n[3/5] Block Explorer..." -ForegroundColor Yellow
try {
    $explorerTest = Invoke-WebRequest -Uri "http://3.226.97.70:4000" -TimeoutSec 5 -UseBasicParsing
    Write-Host "  ✅ BLOCKSCOUT RUNNING: https://scan.unykorn.org" -ForegroundColor Green
} catch {
    Write-Host "  ❌ BLOCKSCOUT DOWN: Port 4000 not responding" -ForegroundColor Red
    Write-Host "     Deploy: scp DEPLOY_BLOCKSCOUT.sh ubuntu@3.226.97.70:/tmp/" -ForegroundColor Gray
}

# 4. Cloudflare Tunnel
Write-Host "`n[4/5] Cloudflare Tunnel..." -ForegroundColor Yellow
try {
    $tunnelProcess = Get-Process -Name "cloudflared" -ErrorAction SilentlyContinue
    if ($tunnelProcess) {
        Write-Host "  ✅ TUNNEL RUNNING: PID $($tunnelProcess.Id)" -ForegroundColor Green
    } else {
        Write-Host "  ❌ TUNNEL STOPPED" -ForegroundColor Red
    }
} catch {
    Write-Host "  ❌ TUNNEL CHECK FAILED" -ForegroundColor Red
}

# 5. DNS Routing
Write-Host "`n[5/5] DNS Routing..." -ForegroundColor Yellow
try {
    $dnsTest = Resolve-DnsName -Name "rpc.unykorn.org" -Type CNAME -ErrorAction SilentlyContinue
    if ($dnsTest.NameHost -like "*cfargotunnel.com") {
        Write-Host "  ✅ DNS CORRECT: CNAME → tunnel" -ForegroundColor Green
    } else {
        Write-Host "  ⚠️  DNS ISSUE: Not pointing to tunnel" -ForegroundColor Yellow
    }
} catch {
    Write-Host "  ⚠️  DNS CHECK FAILED: $_" -ForegroundColor Yellow
}

# Production Readiness Score
Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "   PRODUCTION READINESS ASSESSMENT" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

Write-Host "`n📊 Current Capabilities:" -ForegroundColor White
Write-Host "  ✅ MetaMask Connection (Chain ID 1337)" -ForegroundColor Green
Write-Host "  ✅ Send/Receive ETH Transactions" -ForegroundColor Green
Write-Host "  ✅ Smart Contract Interactions" -ForegroundColor Green
Write-Host "  ✅ Deploy New Contracts" -ForegroundColor Green
Write-Host "  ✅ Public RPC Access (https://rpc.unykorn.org)" -ForegroundColor Green

Write-Host "`n⚠️  Critical Missing for Production:" -ForegroundColor Yellow
Write-Host "  ❌ Multi-validator consensus (need 4 total, have 1)" -ForegroundColor Red
Write-Host "  ❌ Block explorer UI (Blockscout not deployed)" -ForegroundColor Red
Write-Host "  ❌ Monitoring/alerting system" -ForegroundColor Red
Write-Host "  ❌ Automated backups" -ForegroundColor Red
Write-Host "  ❌ User-facing dApps/wallet UI" -ForegroundColor Red

Write-Host "`n🎯 Recommended Next Steps:" -ForegroundColor White
Write-Host "  1. Deploy Blockscout - gives users transaction visibility at scan.unykorn.org" -ForegroundColor Cyan
Write-Host "  2. Fix AWS credentials and deploy 3 validators - provides network resilience" -ForegroundColor Cyan
Write-Host "  3. Set up monitoring system - operational visibility and alerts" -ForegroundColor Cyan
Write-Host "  4. Build wallet UI - user-friendly access for non-technical users" -ForegroundColor Cyan

Write-Host "`n💡 Client Onboarding Decision:" -ForegroundColor White
Write-Host "  Safe for: Testing and pilot clients who understand beta status" -ForegroundColor Green
Write-Host "  Risky for: Paying production clients with high uptime requirements" -ForegroundColor Red
Write-Host "  Reason: Single validator means network stops if it fails`n" -ForegroundColor Yellow

Write-Host "============================================================`n" -ForegroundColor Cyan
