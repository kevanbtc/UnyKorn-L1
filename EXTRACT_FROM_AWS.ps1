###############################################################################
# UNYKORN MAINNET - AWS DATA EXTRACTION SCRIPT
# 
# Purpose: Extract genesis, validator keys, and static-nodes from live AWS
# Usage:   .\EXTRACT_FROM_AWS.ps1 -KeyPath "path\to\your-key.pem"
# 
# CRITICAL: This does NOT modify AWS - it only READS and PRESERVES data
###############################################################################

param(
    [Parameter(Mandatory=$true)]
    [string]$KeyPath,
    
    [Parameter(Mandatory=$false)]
    [string]$AWSValidator1IP = "3.226.97.70",
    
    [Parameter(Mandatory=$false)]
    [string]$AWSValidator2IP = "3.226.97.70",  # Update if validator #2 has different IP
    
    [Parameter(Mandatory=$false)]
    [string]$AWSUser = "ubuntu"
)

$ErrorActionPreference = "Stop"

$MAINNET_DIR = "C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337"
$VALIDATORS_DIR = "$MAINNET_DIR\validators"

###############################################################################
# Pre-Flight Checks
###############################################################################

Write-Host @"
╔══════════════════════════════════════════════════════════════════╗
║                                                                  ║
║              UNYKORN MAINNET - AWS EXTRACTION                    ║
║                    Sealing the Genesis                           ║
║                                                                  ║
╚══════════════════════════════════════════════════════════════════╝
"@ -ForegroundColor Magenta

Write-Host "`n[INFO] Extracting immutable data from AWS validators..." -ForegroundColor Cyan
Write-Host "[INFO] This will NOT modify your live chain" -ForegroundColor Green

# Check SSH key exists
if (-not (Test-Path $KeyPath)) {
    Write-Host "[ERROR] SSH key not found: $KeyPath" -ForegroundColor Red
    exit 1
}

# Test SSH connectivity
Write-Host "`n[STEP 1/4] Testing SSH connectivity to AWS validator #1..." -ForegroundColor Yellow
try {
    ssh -i $KeyPath -o ConnectTimeout=10 -o StrictHostKeyChecking=no "$AWSUser@$AWSValidator1IP" "echo 'Connection successful'" | Out-Null
    Write-Host "[SUCCESS] Connected to AWS validator #1" -ForegroundColor Green
} catch {
    Write-Host "[ERROR] Cannot connect to AWS validator #1 at $AWSValidator1IP" -ForegroundColor Red
    Write-Host "[ERROR] Check: 1) SSH key permissions 2) AWS security group 3) Instance running" -ForegroundColor Red
    exit 1
}

###############################################################################
# STEP 1: Extract Genesis
###############################################################################

Write-Host "`n[STEP 2/4] Extracting genesis.json from AWS validator #1..." -ForegroundColor Yellow

$genesisPath = "/opt/unykorn/besu/data/genesis.json"
$localGenesisPath = "$MAINNET_DIR\genesis-final.json"

Write-Host "[INFO] Retrieving genesis from: $genesisPath" -ForegroundColor Cyan

try {
    $genesisContent = ssh -i $KeyPath "$AWSUser@$AWSValidator1IP" "sudo cat $genesisPath" 2>$null
    
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($genesisContent)) {
        Write-Host "[ERROR] Failed to retrieve genesis.json" -ForegroundColor Red
        Write-Host "[INFO] Trying alternative path: /opt/unykorn/besu/genesis.json" -ForegroundColor Yellow
        
        $genesisContent = ssh -i $KeyPath "$AWSUser@$AWSValidator1IP" "sudo cat /opt/unykorn/besu/genesis.json" 2>$null
        
        if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($genesisContent)) {
            Write-Host "[ERROR] Genesis not found in expected locations" -ForegroundColor Red
            Write-Host "[ACTION] Manually locate genesis.json on AWS and specify path" -ForegroundColor Yellow
            exit 1
        }
    }
    
    # Validate it's valid JSON
    $genesisJson = $genesisContent | ConvertFrom-Json
    $chainId = $genesisJson.config.chainId
    
    if ($chainId -ne 1337) {
        Write-Host "[WARNING] Genesis Chain ID is $chainId (expected 1337)" -ForegroundColor Yellow
        Write-Host "[ACTION] Verify this is the correct genesis file" -ForegroundColor Yellow
    }
    
    # Save to local
    $genesisContent | Out-File -FilePath $localGenesisPath -Encoding UTF8 -NoNewline
    
    Write-Host "[SUCCESS] Genesis sealed to: $localGenesisPath" -ForegroundColor Green
    Write-Host "[INFO] Chain ID: $chainId" -ForegroundColor Cyan
    Write-Host "[INFO] Consensus: $($genesisJson.config.qbft.blockperiodseconds)s block time (QBFT)" -ForegroundColor Cyan
    
} catch {
    Write-Host "[ERROR] Failed to extract genesis: $_" -ForegroundColor Red
    exit 1
}

###############################################################################
# STEP 2: Extract Validator #1 Keys
###############################################################################

Write-Host "`n[STEP 3/4] Extracting validator #1 keys..." -ForegroundColor Yellow

$validator1KeyPath = "/opt/unykorn/besu/data/key"
$validator1PubKeyPath = "/opt/unykorn/besu/data/key.pub"

try {
    # Private key
    $validator1Key = ssh -i $KeyPath "$AWSUser@$AWSValidator1IP" "sudo cat $validator1KeyPath" 2>$null
    
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($validator1Key)) {
        Write-Host "[ERROR] Failed to retrieve validator #1 private key" -ForegroundColor Red
        exit 1
    }
    
    # Public key
    $validator1PubKey = ssh -i $KeyPath "$AWSUser@$AWSValidator1IP" "sudo cat $validator1PubKeyPath" 2>$null
    
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($validator1PubKey)) {
        Write-Host "[WARNING] No public key found (Besu can derive it)" -ForegroundColor Yellow
    }
    
    # Save keys
    $validator1Key | Out-File -FilePath "$VALIDATORS_DIR\validator1.key" -Encoding ASCII -NoNewline
    
    if (-not [string]::IsNullOrWhiteSpace($validator1PubKey)) {
        $validator1PubKey | Out-File -FilePath "$VALIDATORS_DIR\validator1.key.pub" -Encoding ASCII -NoNewline
    }
    
    Write-Host "[SUCCESS] Validator #1 keys sealed" -ForegroundColor Green
    Write-Host "[INFO] Private key: $VALIDATORS_DIR\validator1.key" -ForegroundColor Cyan
    
    # Show key preview (first 16 chars)
    $keyPreview = $validator1Key.Substring(0, [Math]::Min(16, $validator1Key.Length))
    Write-Host "[INFO] Key preview: $keyPreview..." -ForegroundColor Cyan
    
} catch {
    Write-Host "[ERROR] Failed to extract validator #1 keys: $_" -ForegroundColor Red
    exit 1
}

###############################################################################
# STEP 3: Extract Validator #2 Keys (if different IP)
###############################################################################

if ($AWSValidator2IP -ne $AWSValidator1IP) {
    Write-Host "`n[OPTIONAL] Extracting validator #2 keys from $AWSValidator2IP..." -ForegroundColor Yellow
    
    try {
        $validator2KeyPath = "/opt/unykorn/besu-validator-2/data/key"
        $validator2Key = ssh -i $KeyPath "$AWSUser@$AWSValidator2IP" "sudo cat $validator2KeyPath" 2>$null
        
        if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($validator2Key)) {
            $validator2Key | Out-File -FilePath "$VALIDATORS_DIR\validator2.key" -Encoding ASCII -NoNewline
            Write-Host "[SUCCESS] Validator #2 keys sealed" -ForegroundColor Green
        } else {
            Write-Host "[INFO] Validator #2 not found or same as validator #1" -ForegroundColor Cyan
        }
    } catch {
        Write-Host "[INFO] Validator #2 extraction skipped (not critical)" -ForegroundColor Cyan
    }
}

###############################################################################
# STEP 4: Extract static-nodes.json
###############################################################################

Write-Host "`n[STEP 4/4] Extracting static-nodes.json..." -ForegroundColor Yellow

$staticNodesPath = "/opt/unykorn/besu/data/static-nodes.json"
$localStaticNodesPath = "$MAINNET_DIR\static-nodes.json"

try {
    $staticNodesContent = ssh -i $KeyPath "$AWSUser@$AWSValidator1IP" "sudo cat $staticNodesPath" 2>$null
    
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($staticNodesContent)) {
        Write-Host "[WARNING] static-nodes.json not found (may use discovery)" -ForegroundColor Yellow
        Write-Host "[INFO] Creating placeholder static-nodes.json" -ForegroundColor Cyan
        
        # Create empty array
        $staticNodesContent = "[]"
    }
    
    # Validate JSON
    $staticNodesJson = $staticNodesContent | ConvertFrom-Json
    $nodeCount = $staticNodesJson.Count
    
    $staticNodesContent | Out-File -FilePath $localStaticNodesPath -Encoding UTF8 -NoNewline
    
    Write-Host "[SUCCESS] Static nodes sealed: $nodeCount peer(s)" -ForegroundColor Green
    Write-Host "[INFO] Saved to: $localStaticNodesPath" -ForegroundColor Cyan
    
    if ($nodeCount -gt 0) {
        Write-Host "[INFO] Bootnode enodes:" -ForegroundColor Cyan
        $staticNodesJson | ForEach-Object { Write-Host "  - $_" -ForegroundColor Gray }
    }
    
} catch {
    Write-Host "[WARNING] Could not extract static-nodes.json: $_" -ForegroundColor Yellow
    Write-Host "[INFO] You can manually create this later if needed" -ForegroundColor Cyan
}

###############################################################################
# Final Summary
###############################################################################

Write-Host "`n╔══════════════════════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║                                                                  ║" -ForegroundColor Green
Write-Host "║              EXTRACTION COMPLETE - MAINNET SEALED                ║" -ForegroundColor Green
Write-Host "║                                                                  ║" -ForegroundColor Green
Write-Host "╚══════════════════════════════════════════════════════════════════╝" -ForegroundColor Green

Write-Host "`nSealed Artifacts:" -ForegroundColor Cyan
Write-Host "  [✓] genesis-final.json       → $MAINNET_DIR\genesis-final.json" -ForegroundColor Green
Write-Host "  [✓] validator1.key           → $VALIDATORS_DIR\validator1.key" -ForegroundColor Green
Write-Host "  [✓] static-nodes.json        → $MAINNET_DIR\static-nodes.json" -ForegroundColor Green

Write-Host "`n🔒 CRITICAL SECURITY:" -ForegroundColor Yellow
Write-Host "  - Backup validator1.key to encrypted USB drive" -ForegroundColor Yellow
Write-Host "  - Never commit validator keys to git" -ForegroundColor Yellow
Write-Host "  - Store genesis-final.json in version control" -ForegroundColor Yellow

Write-Host "`n🚀 Next Steps:" -ForegroundColor Cyan
Write-Host "  1. Run: .\GENERATE_PROTECTION.ps1" -ForegroundColor White
Write-Host "  2. Run: .\STOP_LOCAL_DEVNET.ps1" -ForegroundColor White
Write-Host "  3. Review: MAINNET_PROTECTION.md" -ForegroundColor White

Write-Host "`n✨ Your mainnet is now sealed and protected." -ForegroundColor Magenta
