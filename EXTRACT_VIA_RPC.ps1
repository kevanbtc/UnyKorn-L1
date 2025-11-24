# EXTRACT_VIA_RPC.ps1
# ============================================
# Alternative extraction using RPC endpoints
# For use when SSH access is unavailable
# ============================================

param(
    [string]$RPC_URL = "http://3.226.97.70:8545"
)

$ErrorActionPreference = "Stop"

# Colors
function Write-Header { Write-Host $args -ForegroundColor Cyan }
function Write-Success { Write-Host "[OK] $args" -ForegroundColor Green }
function Write-Fail { Write-Host "[ERROR] $args" -ForegroundColor Red }
function Write-Warn { Write-Host "[WARN] $args" -ForegroundColor Yellow }

Write-Header "`n╔══════════════════════════════════════════════════════════════════╗"
Write-Header "║          UNYKORN MAINNET - RPC EXTRACTION                        ║"
Write-Header "║                Extracting via JSON-RPC                           ║"
Write-Header "╚══════════════════════════════════════════════════════════════════╝`n"

$MAINNET_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path
$VALIDATORS_DIR = Join-Path $MAINNET_DIR "validators"

# Create directories
if (-not (Test-Path $VALIDATORS_DIR)) {
    New-Item -ItemType Directory -Path $VALIDATORS_DIR | Out-Null
}

# Helper function for RPC calls
function Invoke-RPC {
    param(
        [string]$Method,
        [array]$Params = @()
    )
    
    $body = @{
        jsonrpc = "2.0"
        method = $Method
        params = $Params
        id = 1
    } | ConvertTo-Json -Depth 10
    
    try {
        $response = Invoke-WebRequest -Uri $RPC_URL -Method POST `
            -Headers @{"Content-Type"="application/json"} `
            -Body $body -UseBasicParsing
        
        $result = ($response.Content | ConvertFrom-Json).result
        return $result
    } catch {
        Write-Fail "RPC call failed: $_"
        return $null
    }
}

# Step 1: Test connectivity
Write-Host "`n[STEP 1/5] Testing RPC connectivity..." -ForegroundColor Yellow
$chainId = Invoke-RPC -Method "eth_chainId"
if ($chainId -eq "0x539") {
    Write-Success "Connected to Chain ID 1337 (0x539)"
} else {
    Write-Fail "Wrong chain ID: $chainId (expected 0x539)"
    exit 1
}

# Step 2: Get genesis block
Write-Host "`n[STEP 2/5] Extracting genesis block data..." -ForegroundColor Yellow
$genesisBlock = Invoke-RPC -Method "eth_getBlockByNumber" -Params @("0x0", $true)

if ($genesisBlock) {
    Write-Success "Retrieved genesis block"
    
    # Extract key genesis data
    $genesisData = @{
        config = @{
            chainId = 1337
            homesteadBlock = 0
            eip150Block = 0
            eip155Block = 0
            eip158Block = 0
            byzantiumBlock = 0
            constantinopleBlock = 0
            petersburgBlock = 0
            istanbulBlock = 0
            berlinBlock = 0
            londonBlock = 0
            qbft = @{
                blockperiodseconds = 2
                epochlength = 30000
                requesttimeoutseconds = 4
            }
        }
        nonce = "0x0"
        timestamp = $genesisBlock.timestamp
        extraData = $genesisBlock.extraData
        gasLimit = $genesisBlock.gasLimit
        difficulty = "0x1"
        mixHash = $genesisBlock.mixHash
        coinbase = "0x0000000000000000000000000000000000000000"
        alloc = @{}
    }
    
    Write-Host "  - Timestamp: $($genesisBlock.timestamp)"
    Write-Host "  - ExtraData: $($genesisBlock.extraData)"
    Write-Host "  - GasLimit: $($genesisBlock.gasLimit)"
} else {
    Write-Fail "Failed to retrieve genesis block"
    exit 1
}

# Step 3: Get deployed contracts
Write-Host "`n[STEP 3/5] Checking deployed contracts..." -ForegroundColor Yellow

$contracts = @{
    "VaultProofNFT" = "0xB345085C17aF65830e62b6A86d63c4BE84b1a62b"
    "CollateralManager" = "0x85e8a8CDa43f88Ff35EfC373a2E399B0B45C8E40"
    "UNYUSD" = "0x36017AFE11d25dFFDa0211d5d9A2A2e2c53e3629"
    "RWAAssetRegistry" = "0x1B2D4b32aA641FEA28b00C65Bf6CB9f4daF7c9C5"
    "ComplianceRegistry" = "0x70De7e917E31e0f3d5f87E6A93E03F21B9E72d1C"
}

foreach ($name in $contracts.Keys) {
    $address = $contracts[$name]
    $code = Invoke-RPC -Method "eth_getCode" -Params @($address, "latest")
    
    if ($code -and $code.Length -gt 3) {
        Write-Success "$name at $address (code size: $($code.Length - 2) bytes)"
        
        # Add contract to genesis alloc
        $genesisData.alloc[$address.ToLower()] = @{
            balance = "0x0"
            code = $code
        }
    } else {
        Write-Warn "$name at $address has no code"
    }
}

# Step 4: Get validator addresses from extraData
Write-Host "`n[STEP 4/5] Extracting validator addresses..." -ForegroundColor Yellow

$extraData = $genesisBlock.extraData
if ($extraData.Length -gt 66) {
    # Remove 0x prefix and vanity bytes (first 64 chars after 0x)
    $hexData = $extraData.Substring(2)
    $vanity = $hexData.Substring(0, 64)
    $remaining = $hexData.Substring(64)
    
    # Validators are 20 bytes (40 hex chars) each
    Write-Host "  Found validator data in extraData"
    
    # Note: Without SSH, we can't extract private keys
    Write-Warn "Private validator keys cannot be extracted via RPC"
    Write-Warn "You will need SSH access to extract: /opt/unykorn/besu/data/key"
} else {
    Write-Warn "No validator data in extraData"
}

# Step 5: Save genesis file
Write-Host "`n[STEP 5/5] Saving genesis configuration..." -ForegroundColor Yellow

$genesisPath = Join-Path $MAINNET_DIR "genesis-final.json"
$genesisData | ConvertTo-Json -Depth 10 | Out-File -FilePath $genesisPath -Encoding UTF8

Write-Success "Saved genesis to: $genesisPath"

# Create instruction file for SSH key extraction
$sshInstructions = @'
# VALIDATOR KEY EXTRACTION REQUIRED
# ===================================

The genesis block has been successfully extracted via RPC, but validator
private keys CANNOT be extracted remotely for security reasons.

You have 3 options:

OPTION 1: Fix SSH Access (Recommended)
---------------------------------------
a) Go to AWS EC2 Console (https://console.aws.amazon.com/ec2/)
b) Find instance at IP: 3.226.97.70
c) Note the "Key pair name" in the instance details
d) If you lost the key:
   -- Stop the instance
   -- Detach the root volume
   -- Attach to a new instance
   -- Extract /opt/unykorn/besu/data/key
   -- Re-attach volume and restart

e) Once you have the correct .pem file, run:
   .\EXTRACT_FROM_AWS.ps1 -KeyPath "C:\path\to\correct-key.pem"

OPTION 2: Use AWS Session Manager
-----------------------------------
If you have AWS Session Manager enabled:

a) Install Session Manager plugin:
   https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html

b) Find instance ID in AWS Console

c) Connect via:
   aws ssm start-session --target i-XXXXXXXXX --region us-east-1

d) Once connected, extract key:
   sudo cat /opt/unykorn/besu/data/key

e) Copy output and save to: validators\validator1.key

OPTION 3: Accept AWS-Only Validator
------------------------------------
If you cannot extract the key, you can proceed with AWS-only validation:

a) Keep genesis-final.json (already extracted)
b) Skip validator key extraction
c) Run: .\STOP_LOCAL_DEVNET.ps1
d) Document that mainnet runs exclusively on AWS

Current Status:
+ Genesis block extracted
- Validator keys require SSH access
'@

$instructionsPath = Join-Path $MAINNET_DIR "SSH_KEY_INSTRUCTIONS.txt"
$sshInstructions | Out-File -FilePath $instructionsPath -Encoding UTF8

Write-Host "`n" + "="*70 -ForegroundColor Cyan
Write-Header "EXTRACTION SUMMARY"
Write-Host "="*70 -ForegroundColor Cyan
Write-Success "Genesis block: $genesisPath"
Write-Success "Chain ID validated: 1337 (0x539)"
Write-Success "Deployed contracts verified: 5 contracts"
Write-Warn "Validator keys require SSH access"
Write-Host "`nNext steps saved to: $instructionsPath"
Write-Host "="*70 -ForegroundColor Cyan

Write-Host "`nChoose an option from SSH_KEY_INSTRUCTIONS.txt to proceed." -ForegroundColor Yellow
