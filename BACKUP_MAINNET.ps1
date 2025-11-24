###############################################################################
# BACKUP MAINNET BLOCKCHAIN DATA
# 
# Purpose: Create timestamped backups of validator state
# Usage:   .\BACKUP_MAINNET.ps1 [-Destination "path"]
###############################################################################

param(
    [Parameter(Mandatory=$false)]
    [string]$Destination = "C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337\backups"
)

$ErrorActionPreference = "Stop"

$TIMESTAMP = Get-Date -Format "yyyyMMdd_HHmmss"
$BACKUP_NAME = "mainnet_backup_$TIMESTAMP"
$BACKUP_PATH = "$Destination\$BACKUP_NAME"

Write-Host @"
╔══════════════════════════════════════════════════════════════════╗
║                                                                  ║
║              UNYKORN MAINNET - BACKUP UTILITY                    ║
║                    Chain ID 1337 (PROTECTED)                     ║
║                                                                  ║
╚══════════════════════════════════════════════════════════════════╝
"@ -ForegroundColor Cyan

Write-Host "`n[INFO] Creating backup: $BACKUP_NAME" -ForegroundColor Cyan

# Create backup directory
if (-not (Test-Path $Destination)) {
    New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    Write-Host "[INFO] Created backup directory: $Destination" -ForegroundColor Cyan
}

New-Item -ItemType Directory -Path $BACKUP_PATH -Force | Out-Null

###############################################################################
# Backup Genesis and Keys
###############################################################################

Write-Host "`n[STEP 1/3] Backing up sealed artifacts..." -ForegroundColor Yellow

$artifactsToBackup = @(
    "genesis-final.json",
    "static-nodes.json",
    "mainnet-lock.flag",
    "validators\validator1.key"
)

$MAINNET_DIR = "C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337"

foreach ($artifact in $artifactsToBackup) {
    $sourcePath = Join-Path $MAINNET_DIR $artifact
    
    if (Test-Path $sourcePath) {
        $destPath = Join-Path $BACKUP_PATH $artifact
        $destDir = Split-Path $destPath -Parent
        
        if (-not (Test-Path $destDir)) {
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        }
        
        Copy-Item $sourcePath $destPath -Force
        Write-Host "  [✓] Backed up: $artifact" -ForegroundColor Green
    } else {
        Write-Host "  [!] Not found: $artifact" -ForegroundColor Yellow
    }
}

###############################################################################
# Backup Docker Volumes
###############################################################################

Write-Host "`n[STEP 2/3] Backing up Docker volumes..." -ForegroundColor Yellow

# Check if validators are running
$validator1Running = docker ps --filter "name=unykorn-mainnet-validator1" --format "{{.Names}}"

if ($validator1Running) {
    Write-Host "[WARNING] Validators are running - backup may be inconsistent" -ForegroundColor Yellow
    Write-Host "[INFO] For best results, stop validators first: .\STOP_MAINNET.ps1" -ForegroundColor Cyan
    Write-Host "[ACTION] Continue anyway? (y/N)" -ForegroundColor Yellow
    $response = Read-Host
    
    if ($response -ne "y" -and $response -ne "Y") {
        Write-Host "[INFO] Backup cancelled - stop validators and try again" -ForegroundColor Cyan
        exit 0
    }
}

# Export validator1 volume
Write-Host "[INFO] Exporting validator1 blockchain data..." -ForegroundColor Cyan

$validator1VolumePath = "$BACKUP_PATH\validator1_data.tar.gz"

docker run --rm `
    -v unykorn_mainnet_validator1_data:/data `
    -v "${BACKUP_PATH}:/backup" `
    ubuntu:latest `
    tar czf /backup/validator1_data.tar.gz -C /data . 2>$null

if ($LASTEXITCODE -eq 0) {
    $volumeSize = (Get-Item $validator1VolumePath).Length / 1GB
    Write-Host "  [✓] Validator1 data backed up ($([math]::Round($volumeSize, 2)) GB)" -ForegroundColor Green
} else {
    Write-Host "  [!] Failed to backup validator1 data" -ForegroundColor Red
}

# Export validator2 volume (if exists)
$validator2VolumeExists = docker volume ls --filter "name=unykorn_mainnet_validator2_data" --format "{{.Name}}"

if ($validator2VolumeExists) {
    Write-Host "[INFO] Exporting validator2 blockchain data..." -ForegroundColor Cyan
    
    $validator2VolumePath = "$BACKUP_PATH\validator2_data.tar.gz"
    
    docker run --rm `
        -v unykorn_mainnet_validator2_data:/data `
        -v "${BACKUP_PATH}:/backup" `
        ubuntu:latest `
        tar czf /backup/validator2_data.tar.gz -C /data . 2>$null
    
    if ($LASTEXITCODE -eq 0) {
        $volume2Size = (Get-Item $validator2VolumePath).Length / 1GB
        Write-Host "  [✓] Validator2 data backed up ($([math]::Round($volume2Size, 2)) GB)" -ForegroundColor Green
    } else {
        Write-Host "  [!] Failed to backup validator2 data" -ForegroundColor Red
    }
}

###############################################################################
# Create Backup Metadata
###############################################################################

Write-Host "`n[STEP 3/3] Creating backup metadata..." -ForegroundColor Yellow

# Get current block number
try {
    $response = Invoke-RestMethod -Uri "http://localhost:8545" `
        -Method Post `
        -ContentType "application/json" `
        -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' `
        -ErrorAction SilentlyContinue
    
    $blockNumber = [Convert]::ToInt64($response.result, 16)
} catch {
    $blockNumber = "UNKNOWN (validators not running)"
}

$metadata = @"
UNYKORN MAINNET BACKUP
======================

Backup Date: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
Backup Name: $BACKUP_NAME
Chain ID: 1337
Block Height: $blockNumber

Backed Up Artifacts:
-------------------
- genesis-final.json (immutable genesis)
- static-nodes.json (bootnode list)
- validators/validator1.key (validator identity)
- validator1_data.tar.gz (blockchain database)
- validator2_data.tar.gz (blockchain database)
- mainnet-lock.flag (protection flag)

Restore Instructions:
--------------------
1. Stop all validators: .\STOP_MAINNET.ps1 -Remove
2. Extract backup: tar -xzf validator1_data.tar.gz
3. Restore Docker volume: docker run --rm -v unykorn_mainnet_validator1_data:/data -v ./validator1_data:/backup ubuntu bash -c "cd /data && tar xzf /backup/validator1_data.tar.gz"
4. Copy sealed artifacts back to mainnet directory
5. Restart validators: .\START_MAINNET.ps1

CRITICAL: Never delete validator keys - they are your sovereign identity

Backup Size:
-----------
$(Get-ChildItem $BACKUP_PATH -Recurse | Measure-Object -Property Length -Sum | Select-Object @{Name="TotalGB";Expression={[math]::Round($_.Sum / 1GB, 2)}}).TotalGB GB

"@

$metadata | Out-File -FilePath "$BACKUP_PATH\BACKUP_INFO.txt" -Encoding UTF8
Write-Host "  [✓] Backup metadata created" -ForegroundColor Green

###############################################################################
# Final Summary
###############################################################################

Write-Host "`n╔══════════════════════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║                                                                  ║" -ForegroundColor Green
Write-Host "║              BACKUP COMPLETE                                     ║" -ForegroundColor Green
Write-Host "║                                                                  ║" -ForegroundColor Green
Write-Host "╚══════════════════════════════════════════════════════════════════╝" -ForegroundColor Green

Write-Host "`nBackup Location:" -ForegroundColor Cyan
Write-Host "  $BACKUP_PATH" -ForegroundColor White

Write-Host "`nBackup Contents:" -ForegroundColor Cyan
Get-ChildItem $BACKUP_PATH -Recurse | ForEach-Object {
    $size = if ($_.PSIsContainer) { "-" } else { "{0:N2} MB" -f ($_.Length / 1MB) }
    Write-Host "  $($_.Name) - $size" -ForegroundColor Gray
}

Write-Host "`n🔒 Security Recommendations:" -ForegroundColor Yellow
Write-Host "  - Store backup on encrypted external drive" -ForegroundColor White
Write-Host "  - Upload to encrypted cloud storage (AWS S3 with encryption)" -ForegroundColor White
Write-Host "  - Keep at least 3 backup copies (3-2-1 rule)" -ForegroundColor White
Write-Host "  - Test restore procedure quarterly" -ForegroundColor White

Write-Host "`n✨ Your mainnet is backed up and protected." -ForegroundColor Magenta
