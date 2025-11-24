# OPEN UNYKORN ENDPOINTS IN BROWSER
# Quick script to visually verify all public endpoints

Write-Host "`n╔══════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║  OPENING UNYKORN ENDPOINTS         ║" -ForegroundColor Cyan
Write-Host "╚══════════════════════════════════════╝`n" -ForegroundColor Cyan

# Check tunnel status
$tunnel = Get-Process -Name cloudflared -ErrorAction SilentlyContinue
if (-not $tunnel) {
    Write-Host "⚠️  WARNING: Tunnel not running!" -ForegroundColor Red
    Write-Host "   Public URLs won't work until tunnel starts.`n" -ForegroundColor Yellow
    $start = Read-Host "Start tunnel now? (y/n)"
    if ($start -eq 'y') {
        & "$PSScriptRoot\START_CLOUDFLARE_TUNNEL.ps1"
        Start-Sleep -Seconds 5
    }
} else {
    Write-Host "✅ Tunnel is running (PID: $($tunnel.Id -join ', '))`n" -ForegroundColor Green
}

# Test direct validator access
Write-Host "[1/3] Testing Validator..." -ForegroundColor Yellow
try {
    $rpc = Invoke-RestMethod -Uri "http://3.226.97.70:8545" `
        -Method POST `
        -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","id":1}' `
        -ContentType "application/json" `
        -TimeoutSec 5 `
        -ErrorAction Stop
    
    $blockNum = [convert]::ToInt32($rpc.result, 16)
    Write-Host "  ✅ Validator OK - Block: $blockNum`n" -ForegroundColor Green
} catch {
    Write-Host "  ❌ Validator not responding`n" -ForegroundColor Red
}

# Open explorer
Write-Host "[2/3] Opening Explorer..." -ForegroundColor Yellow
Start-Process "https://scan.unykorn.org"
Write-Host "  ✅ Browser opened: https://scan.unykorn.org`n" -ForegroundColor Green

Start-Sleep -Seconds 2

# Test RPC endpoint
Write-Host "[3/3] Testing Public RPC..." -ForegroundColor Yellow
try {
    $publicRpc = Invoke-RestMethod -Uri "https://rpc.unykorn.org" `
        -Method POST `
        -Body '{"jsonrpc":"2.0","method":"eth_chainId","id":1}' `
        -ContentType "application/json" `
        -TimeoutSec 10 `
        -ErrorAction Stop
    
    $chainId = [convert]::ToInt32($publicRpc.result, 16)
    Write-Host "  ✅ Public RPC OK - Chain ID: $chainId`n" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  Public RPC timeout (tunnel may need a moment)`n" -ForegroundColor Yellow
}

Write-Host "╔══════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║  ENDPOINTS OPENED IN BROWSER       ║" -ForegroundColor Green
Write-Host "╚══════════════════════════════════════╝`n" -ForegroundColor Green

Write-Host "Public URLs:" -ForegroundColor Cyan
Write-Host "  RPC:      https://rpc.unykorn.org" -ForegroundColor White
Write-Host "  Explorer: https://scan.unykorn.org" -ForegroundColor White
Write-Host "  WebSocket: https://ws.unykorn.org`n" -ForegroundColor White

Write-Host "Direct Access:" -ForegroundColor Cyan
Write-Host "  Validator: http://3.226.97.70:8545`n" -ForegroundColor White
