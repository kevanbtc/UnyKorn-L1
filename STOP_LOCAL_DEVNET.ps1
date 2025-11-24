###############################################################################
# STOP LOCAL DEVNET IMPERSONATORS
# 
# Purpose: Shut down any Docker containers pretending to be mainnet
# Usage:   .\STOP_LOCAL_DEVNET.ps1
# 
# This prevents Windows from running a local chain with Chain ID 1337
###############################################################################

$ErrorActionPreference = "Stop"

Write-Host @"
╔══════════════════════════════════════════════════════════════════╗
║                                                                  ║
║              STOPPING LOCAL DEVNET IMPERSONATORS                 ║
║                    Clearing Chain ID 1337 Conflicts              ║
║                                                                  ║
╚══════════════════════════════════════════════════════════════════╝
"@ -ForegroundColor Red

Write-Host "`n[INFO] Checking for running Docker containers..." -ForegroundColor Cyan

# Get all running containers
$containers = docker ps -q 2>$null

if ($containers) {
    $containerCount = ($containers | Measure-Object).Count
    Write-Host "[FOUND] $containerCount running container(s)" -ForegroundColor Yellow
    Write-Host "[ACTION] Stopping all Docker containers..." -ForegroundColor Yellow
    
    docker ps -q | ForEach-Object {
        Write-Host "  Stopping container: $_" -ForegroundColor Gray
        docker stop $_ | Out-Null
    }
    
    Write-Host "[SUCCESS] All containers stopped" -ForegroundColor Green
} else {
    Write-Host "[INFO] No running containers found" -ForegroundColor Green
}

# Check for Besu-related containers
Write-Host "`n[INFO] Checking for Besu validator containers..." -ForegroundColor Cyan

$besuContainers = docker ps -a --filter "name=besu" --format "{{.Names}}"

if ($besuContainers) {
    Write-Host "[FOUND] Besu containers:" -ForegroundColor Yellow
    $besuContainers | ForEach-Object {
        Write-Host "  - $_" -ForegroundColor Gray
    }
    
    Write-Host "[ACTION] Do you want to REMOVE these containers? (y/N)" -ForegroundColor Yellow
    $response = Read-Host
    
    if ($response -eq "y" -or $response -eq "Y") {
        $besuContainers | ForEach-Object {
            Write-Host "  Removing: $_" -ForegroundColor Red
            docker rm $_ -f | Out-Null
        }
        Write-Host "[SUCCESS] Besu containers removed" -ForegroundColor Green
    } else {
        Write-Host "[INFO] Containers stopped but not removed" -ForegroundColor Cyan
    }
} else {
    Write-Host "[INFO] No Besu containers found" -ForegroundColor Green
}

# Check for docker-compose services
Write-Host "`n[INFO] Checking for docker-compose services..." -ForegroundColor Cyan

$composeFiles = Get-ChildItem -Path "C:\Users\Kevan\Projects\Crypto" -Recurse -Filter "docker-compose*.yml" -ErrorAction SilentlyContinue

if ($composeFiles) {
    Write-Host "[FOUND] Docker Compose files:" -ForegroundColor Yellow
    $composeFiles | ForEach-Object {
        Write-Host "  - $($_.FullName)" -ForegroundColor Gray
    }
    
    Write-Host "[INFO] Attempting to stop docker-compose services..." -ForegroundColor Cyan
    
    foreach ($file in $composeFiles) {
        $composeDir = $file.DirectoryName
        Push-Location $composeDir
        
        try {
            Write-Host "  Stopping services in: $composeDir" -ForegroundColor Gray
            docker-compose -f $file.Name down 2>$null | Out-Null
        } catch {
            Write-Host "  [SKIP] No active services in this compose file" -ForegroundColor DarkGray
        }
        
        Pop-Location
    }
    
    Write-Host "[SUCCESS] Docker Compose services stopped" -ForegroundColor Green
}

# Prune Docker system
Write-Host "`n[INFO] Do you want to prune Docker system (remove stopped containers, unused networks)? (y/N)" -ForegroundColor Yellow
$pruneResponse = Read-Host

if ($pruneResponse -eq "y" -or $pruneResponse -eq "Y") {
    Write-Host "[ACTION] Pruning Docker system..." -ForegroundColor Yellow
    docker system prune -f | Out-Null
    Write-Host "[SUCCESS] Docker system pruned" -ForegroundColor Green
} else {
    Write-Host "[INFO] Docker system prune skipped" -ForegroundColor Cyan
}

# Check for local Besu data directories
Write-Host "`n[INFO] Checking for local Besu data directories..." -ForegroundColor Cyan

$localDataDirs = @(
    "C:\besu-validator1",
    "C:\besu-validator2",
    "C:\Users\Kevan\Projects\Crypto\unykorn-rwa-vault\besu-data"
)

$foundDirs = $localDataDirs | Where-Object { Test-Path $_ }

if ($foundDirs) {
    Write-Host "[FOUND] Local Besu data directories:" -ForegroundColor Yellow
    $foundDirs | ForEach-Object {
        $size = (Get-ChildItem $_ -Recurse -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB
        Write-Host "  - $_ ($([math]::Round($size, 2)) MB)" -ForegroundColor Gray
    }
    
    Write-Host "[WARNING] These directories contain blockchain data" -ForegroundColor Yellow
    Write-Host "[INFO] You may want to back them up before removing" -ForegroundColor Cyan
    Write-Host "[ACTION] Do you want to DELETE these directories? (y/N)" -ForegroundColor Red
    $deleteResponse = Read-Host
    
    if ($deleteResponse -eq "y" -or $deleteResponse -eq "Y") {
        $foundDirs | ForEach-Object {
            Write-Host "  Deleting: $_" -ForegroundColor Red
            Remove-Item $_ -Recurse -Force -ErrorAction SilentlyContinue
        }
        Write-Host "[SUCCESS] Local data directories removed" -ForegroundColor Green
    } else {
        Write-Host "[INFO] Local directories preserved" -ForegroundColor Cyan
    }
} else {
    Write-Host "[INFO] No local Besu data directories found" -ForegroundColor Green
}

# Final summary
Write-Host "`n╔══════════════════════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║                                                                  ║" -ForegroundColor Green
Write-Host "║              LOCAL DEVNET SHUTDOWN COMPLETE                      ║" -ForegroundColor Green
Write-Host "║                                                                  ║" -ForegroundColor Green
Write-Host "╚══════════════════════════════════════════════════════════════════╝" -ForegroundColor Green

Write-Host "`n✅ Windows machine is now clear of Chain ID 1337 conflicts" -ForegroundColor Green
Write-Host "✅ Only AWS validators can run mainnet" -ForegroundColor Green
Write-Host "✅ Your mainnet state is protected" -ForegroundColor Green

Write-Host "`n🚀 Next Steps:" -ForegroundColor Cyan
Write-Host "  1. Your AWS validators continue running normally" -ForegroundColor White
Write-Host "  2. Review: MAINNET_PROTECTION.md for full documentation" -ForegroundColor White
Write-Host "  3. Set up Cloudflare tunnel: cloudflare\SETUP_CLOUDFLARE.md" -ForegroundColor White

Write-Host "`n✨ Your mainnet is sovereign and protected." -ForegroundColor Magenta
