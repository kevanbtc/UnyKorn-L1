# START_CLOUDFLARE_TUNNEL.ps1
# Start Cloudflare Tunnel for Unykorn Mainnet
# Exposes RPC, WebSocket, and Explorer via Cloudflare

$ErrorActionPreference = "Stop"

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   UNYKORN MAINNET - CLOUDFLARE TUNNEL" -ForegroundColor Cyan
Write-Host "   Connecting to rpc.unykorn.org" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

# Check if cloudflared is installed
$env:PATH += ";$env:USERPROFILE"
if (-not (Get-Command cloudflared -ErrorAction SilentlyContinue)) {
    Write-Host "" -ForegroundColor Red
    Write-Host "[ERROR] cloudflared not found" -ForegroundColor Red
    Write-Host "[INFO] Install from: https://developers.cloudflare.com/cloudflare-one/connections/connect-apps/install-and-setup/installation/" -ForegroundColor Yellow
    Write-Host "" -ForegroundColor Cyan
    Write-Host "Quick install:" -ForegroundColor Cyan
    Write-Host "  winget install --id Cloudflare.cloudflared" -ForegroundColor White
    exit 1
}

Write-Host "" -ForegroundColor Green
Write-Host "[OK] cloudflared found" -ForegroundColor Green

# Check for config file (new method) or token (legacy)
$configFile = Join-Path $PSScriptRoot "cloudflare-tunnel.yml"
$hasConfig = Test-Path $configFile

if ($hasConfig) {
    Write-Host "[OK] Using tunnel config: $configFile" -ForegroundColor Green
} else {
    Write-Host "[INFO] No config file found, checking for token..." -ForegroundColor Yellow
    
    # Load environment variables for token method
    if (Test-Path ".\.env") {
        Get-Content ".\.env" | ForEach-Object {
            if ($_ -match '^([^=]+)=(.*)$') {
                $name = $matches[1].Trim()
                $value = $matches[2].Trim()
                [Environment]::SetEnvironmentVariable($name, $value, "Process")
                Write-Host "[OK] Loaded: $name" -ForegroundColor Green
            }
        }
    }
    
    $tunnelToken = $env:CLOUDFLARE_TUNNEL_TOKEN
    if (-not $tunnelToken) {
        Write-Host "[ERROR] No config file and no CLOUDFLARE_TUNNEL_TOKEN in .env" -ForegroundColor Red
        Write-Host "[INFO] Run tunnel setup first or create cloudflare-tunnel.yml" -ForegroundColor Yellow
        exit 1
    }
}

# Check mainnet connectivity
Write-Host "" -ForegroundColor Yellow
Write-Host "[INFO] Testing mainnet connectivity..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "http://3.226.97.70:8545" `
        -Method POST `
        -Headers @{"Content-Type"="application/json"} `
        -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' `
        -UseBasicParsing -TimeoutSec 5

    $block = [Convert]::ToInt32((($response.Content | ConvertFrom-Json).result), 16)
    Write-Host "[OK] Mainnet responding at block: $block" -ForegroundColor Green
} catch {
    Write-Host "[WARN] Cannot reach mainnet validator at 3.226.97.70:8545" -ForegroundColor Yellow
    Write-Host "[INFO] Continuing anyway - tunnel will connect when validator is available" -ForegroundColor Cyan
}

# Start tunnel
Write-Host "" -ForegroundColor Yellow
Write-Host "[INFO] Starting Cloudflare tunnel..." -ForegroundColor Yellow
Write-Host "[INFO] This will run in foreground - press Ctrl+C to stop" -ForegroundColor Cyan
Write-Host "" -ForegroundColor White
Write-Host "Tunnel endpoints:" -ForegroundColor White
Write-Host "  https://rpc.unykorn.org     -> AWS RPC (8545)" -ForegroundColor Green
Write-Host "  https://ws.unykorn.org      -> WebSocket (8546)" -ForegroundColor Green
Write-Host "  https://scan.unykorn.org    -> Blockscout Explorer" -ForegroundColor Green
Write-Host "" -ForegroundColor White

if ($hasConfig) {
    cloudflared tunnel --config $configFile run
} else {
    cloudflared tunnel --no-autoupdate run --token $tunnelToken
}
