###############################################################################
# STOP MAINNET VALIDATORS
# 
# Purpose: Gracefully stop mainnet validators without losing state
# Usage:   .\STOP_MAINNET.ps1
###############################################################################

param(
    [Parameter(Mandatory=$false)]
    [switch]$Remove
)

$ErrorActionPreference = "Stop"

$MAINNET_DIR = "C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337"

Write-Host @"
╔══════════════════════════════════════════════════════════════════╗
║                                                                  ║
║              UNYKORN MAINNET - STOP VALIDATORS                   ║
║                    Chain ID 1337 (PROTECTED)                     ║
║                                                                  ║
╚══════════════════════════════════════════════════════════════════╝
"@ -ForegroundColor Yellow

Write-Host "`n[INFO] Stopping mainnet validators..." -ForegroundColor Cyan

Push-Location $MAINNET_DIR

try {
    if ($Remove) {
        Write-Host "[WARNING] Remove flag set - containers will be deleted" -ForegroundColor Red
        Write-Host "[INFO] Blockchain data will be preserved in Docker volumes" -ForegroundColor Cyan
        docker-compose -f docker-compose-mainnet.yml down
    } else {
        Write-Host "[INFO] Stopping containers (preserving containers and volumes)" -ForegroundColor Cyan
        docker-compose -f docker-compose-mainnet.yml stop
    }
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[SUCCESS] Validators stopped" -ForegroundColor Green
    } else {
        Write-Host "[ERROR] Failed to stop validators" -ForegroundColor Red
        exit 1
    }
    
} catch {
    Write-Host "[ERROR] Failed to stop validators: $_" -ForegroundColor Red
    Pop-Location
    exit 1
}

Pop-Location

Write-Host "`n╔══════════════════════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║                                                                  ║" -ForegroundColor Green
Write-Host "║              MAINNET VALIDATORS STOPPED                          ║" -ForegroundColor Green
Write-Host "║                                                                  ║" -ForegroundColor Green
Write-Host "╚══════════════════════════════════════════════════════════════════╝" -ForegroundColor Green

Write-Host "`n✅ Validators stopped gracefully" -ForegroundColor Green
Write-Host "✅ Blockchain state preserved in volumes" -ForegroundColor Green
Write-Host "✅ Genesis and keys remain sealed" -ForegroundColor Green

Write-Host "`nTo restart validators:" -ForegroundColor Cyan
Write-Host "  .\START_MAINNET.ps1" -ForegroundColor White

Write-Host "`n✨ Mainnet state is protected." -ForegroundColor Magenta
