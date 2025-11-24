###############################################################################
# START MAINNET VALIDATORS
# 
# Purpose: Start production Besu validators with sealed genesis
# Usage:   .\START_MAINNET.ps1
# 
# CRITICAL: Only run this on AWS - NOT on local Windows machine
###############################################################################

param(
    [Parameter(Mandatory=$false)]
    [switch]$SkipLockCheck
)

$ErrorActionPreference = "Stop"

$MAINNET_DIR = "C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337"
$LOCK_FILE = "$MAINNET_DIR\mainnet-lock.flag"

###############################################################################
# Protection Check
###############################################################################

Write-Host @"
╔══════════════════════════════════════════════════════════════════╗
║                                                                  ║
║              UNYKORN MAINNET - START VALIDATORS                  ║
║                    Chain ID 1337 (PROTECTED)                     ║
║                                                                  ║
╚══════════════════════════════════════════════════════════════════╝
"@ -ForegroundColor Magenta

# Check if lock file exists
if (-not (Test-Path $LOCK_FILE)) {
    Write-Host "`n[ERROR] mainnet-lock.flag NOT FOUND" -ForegroundColor Red
    Write-Host "[ERROR] This indicates mainnet extraction has not been completed" -ForegroundColor Red
    Write-Host "[ACTION] Run: .\EXTRACT_FROM_AWS.ps1 first" -ForegroundColor Yellow
    exit 1
}

Write-Host "`n[✓] Mainnet lock file verified" -ForegroundColor Green

# Verify sealed artifacts exist
$requiredFiles = @(
    "$MAINNET_DIR\genesis-final.json",
    "$MAINNET_DIR\validators\validator1.key",
    "$MAINNET_DIR\docker-compose-mainnet.yml"
)

$missingFiles = $requiredFiles | Where-Object { -not (Test-Path $_) }

if ($missingFiles) {
    Write-Host "`n[ERROR] Missing required files:" -ForegroundColor Red
    $missingFiles | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    Write-Host "[ACTION] Run: .\EXTRACT_FROM_AWS.ps1 to seal mainnet artifacts" -ForegroundColor Yellow
    exit 1
}

Write-Host "[✓] All sealed artifacts verified" -ForegroundColor Green

###############################################################################
# Docker Check
###############################################################################

Write-Host "`n[INFO] Checking Docker..." -ForegroundColor Cyan

try {
    docker --version | Out-Null
    docker ps | Out-Null
    Write-Host "[✓] Docker is running" -ForegroundColor Green
} catch {
    Write-Host "[ERROR] Docker is not running or not installed" -ForegroundColor Red
    Write-Host "[ACTION] Start Docker Desktop and try again" -ForegroundColor Yellow
    exit 1
}

###############################################################################
# Start Validators
###############################################################################

Write-Host "`n[INFO] Starting mainnet validators..." -ForegroundColor Cyan

Push-Location $MAINNET_DIR

try {
    # Pull latest Besu image
    Write-Host "[INFO] Pulling latest Besu image..." -ForegroundColor Cyan
    docker pull hyperledger/besu:latest | Out-Null
    
    # Start services
    Write-Host "[INFO] Starting docker-compose services..." -ForegroundColor Cyan
    docker-compose -f docker-compose-mainnet.yml up -d
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[SUCCESS] Validators started" -ForegroundColor Green
    } else {
        Write-Host "[ERROR] Failed to start validators" -ForegroundColor Red
        exit 1
    }
    
} catch {
    Write-Host "[ERROR] Failed to start validators: $_" -ForegroundColor Red
    Pop-Location
    exit 1
}

Pop-Location

###############################################################################
# Health Check
###############################################################################

Write-Host "`n[INFO] Waiting for validators to initialize (30 seconds)..." -ForegroundColor Cyan
Start-Sleep -Seconds 30

Write-Host "[INFO] Checking validator health..." -ForegroundColor Cyan

# Check validator #1 RPC
try {
    $response = Invoke-RestMethod -Uri "http://localhost:8545" `
        -Method Post `
        -ContentType "application/json" `
        -Body '{"jsonrpc":"2.0","method":"eth_chainId","params":[],"id":1}' `
        -ErrorAction Stop
    
    $chainIdDec = [Convert]::ToInt64($response.result, 16)
    
    if ($chainIdDec -eq 1337) {
        Write-Host "[✓] Validator #1 RPC responding | Chain ID: 1337" -ForegroundColor Green
    } else {
        Write-Host "[ERROR] Validator #1 Chain ID mismatch: $chainIdDec" -ForegroundColor Red
    }
} catch {
    Write-Host "[WARNING] Validator #1 RPC not yet ready (may need more time)" -ForegroundColor Yellow
}

# Check validator #2 RPC
try {
    $response2 = Invoke-RestMethod -Uri "http://localhost:8547" `
        -Method Post `
        -ContentType "application/json" `
        -Body '{"jsonrpc":"2.0","method":"eth_chainId","params":[],"id":1}' `
        -ErrorAction Stop
    
    $chainIdDec2 = [Convert]::ToInt64($response2.result, 16)
    
    if ($chainIdDec2 -eq 1337) {
        Write-Host "[✓] Validator #2 RPC responding | Chain ID: 1337" -ForegroundColor Green
    } else {
        Write-Host "[ERROR] Validator #2 Chain ID mismatch: $chainIdDec2" -ForegroundColor Red
    }
} catch {
    Write-Host "[WARNING] Validator #2 RPC not yet ready (may need more time)" -ForegroundColor Yellow
}

###############################################################################
# Final Summary
###############################################################################

Write-Host "`n╔══════════════════════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║                                                                  ║" -ForegroundColor Green
Write-Host "║              MAINNET VALIDATORS STARTED                          ║" -ForegroundColor Green
Write-Host "║                                                                  ║" -ForegroundColor Green
Write-Host "╚══════════════════════════════════════════════════════════════════╝" -ForegroundColor Green

Write-Host "`nValidator Endpoints:" -ForegroundColor Cyan
Write-Host "  Validator #1 RPC:  http://localhost:8545" -ForegroundColor White
Write-Host "  Validator #1 WS:   ws://localhost:8546" -ForegroundColor White
Write-Host "  Validator #2 RPC:  http://localhost:8547" -ForegroundColor White
Write-Host "  Validator #2 WS:   ws://localhost:8548" -ForegroundColor White

Write-Host "`nMonitoring:" -ForegroundColor Cyan
Write-Host "  View logs:         docker-compose -f docker-compose-mainnet.yml logs -f" -ForegroundColor White
Write-Host "  Validator #1 logs: docker logs unykorn-mainnet-validator1 -f" -ForegroundColor White
Write-Host "  Validator #2 logs: docker logs unykorn-mainnet-validator2 -f" -ForegroundColor White

Write-Host "`nManagement:" -ForegroundColor Cyan
Write-Host "  Stop validators:   .\STOP_MAINNET.ps1" -ForegroundColor White
Write-Host "  Backup chain:      .\BACKUP_MAINNET.ps1" -ForegroundColor White
Write-Host "  Check health:      .\HEALTH_CHECK_MAINNET.ps1" -ForegroundColor White

Write-Host "`n✨ Mainnet is running with sealed genesis and protected keys." -ForegroundColor Magenta
