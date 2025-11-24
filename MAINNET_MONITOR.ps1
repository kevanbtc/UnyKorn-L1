# MAINNET_MONITOR.ps1
# Real-time monitoring for Unykorn Mainnet
# Shows validator status, block height, tunnel health, and endpoint connectivity

$ErrorActionPreference = "Continue"

function Get-ColorBlock {
    param($Status)
    switch ($Status) {
        "OK" { return "[OK]", "Green" }
        "WARN" { return "[WARN]", "Yellow" }
        "ERROR" { return "[ERROR]", "Red" }
        "INFO" { return "[INFO]", "Cyan" }
        default { return "[?]", "White" }
    }
}

function Test-Endpoint {
    param($Url, $Name)
    try {
        $response = Invoke-WebRequest -Uri $Url -Method POST `
            -Headers @{"Content-Type"="application/json"} `
            -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' `
            -UseBasicParsing -TimeoutSec 5
        $block = [Convert]::ToInt32((($response.Content | ConvertFrom-Json).result), 16)
        Write-Host "  $Name" -NoNewline
        Write-Host " Block: $block" -ForegroundColor Green
        return $block
    } catch {
        Write-Host "  $Name" -NoNewline
        Write-Host " UNREACHABLE" -ForegroundColor Red
        return $null
    }
}

while ($true) {
    Clear-Host
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "          UNYKORN MAINNET - LIVE MONITOR" -ForegroundColor Cyan
    Write-Host "          Chain ID: 1337 | QBFT Consensus" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""
    
    # Tunnel Status
    $tunnel = Get-Process cloudflared -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($tunnel) {
        Write-Host "[OK] Cloudflare Tunnel: RUNNING (PID: $($tunnel.Id))" -ForegroundColor Green
        $uptime = (Get-Date) - $tunnel.StartTime
        Write-Host "     Uptime: $($uptime.Hours)h $($uptime.Minutes)m" -ForegroundColor Gray
    } else {
        Write-Host "[ERROR] Cloudflare Tunnel: NOT RUNNING" -ForegroundColor Red
    }
    Write-Host ""
    
    # Validator Status
    Write-Host "Validators:" -ForegroundColor White
    $awsBlock = Test-Endpoint "http://3.226.97.70:8545" "  AWS Validator #1"
    Write-Host ""
    
    # Public Endpoints
    Write-Host "Public Endpoints:" -ForegroundColor White
    $rpcBlock = Test-Endpoint "https://rpc.unykorn.org" "  rpc.unykorn.org "
    Write-Host ""
    
    # Block Production Rate
    if ($awsBlock -and $awsBlock -gt 0) {
        Write-Host "Network Status:" -ForegroundColor White
        Write-Host "  Block Height: $awsBlock" -ForegroundColor Green
        Write-Host "  Block Time: 2 seconds (QBFT)" -ForegroundColor Gray
        $blocksPerMin = 30
        Write-Host "  Blocks/min: ~$blocksPerMin" -ForegroundColor Gray
    }
    Write-Host ""
    
    # DNS Propagation Check
    if (-not $rpcBlock -and $awsBlock) {
        Write-Host "[INFO] RPC unreachable but validator alive" -ForegroundColor Yellow
        Write-Host "       Possible causes:" -ForegroundColor Yellow
        Write-Host "       1. DNS still propagating (wait 5-15 min)" -ForegroundColor Gray
        Write-Host "       2. DNS records not configured (run FIX_CLOUDFLARE_DNS.ps1)" -ForegroundColor Gray
        Write-Host "       3. Tunnel routing misconfigured" -ForegroundColor Gray
    }
    
    Write-Host ""
    Write-Host "------------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host "Press Ctrl+C to exit | Refreshing every 10 seconds..." -ForegroundColor DarkGray
    Write-Host "============================================================" -ForegroundColor Cyan
    
    Start-Sleep -Seconds 10
}
