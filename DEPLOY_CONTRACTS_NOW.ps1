# =============================================================================
# DEPLOY ALL UNYKORN SMART CONTRACTS TO MAINNET
# =============================================================================

Write-Host "`n═══════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "  UNYKORN MAINNET - SMART CONTRACT DEPLOYMENT" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════`n" -ForegroundColor Cyan

# Check if we're in the right directory
if (!(Test-Path "hardhat.config.js")) {
    Write-Host "ERROR: Not in project root directory" -ForegroundColor Red
    exit 1
}

# Check if node_modules exists
if (!(Test-Path "node_modules")) {
    Write-Host "Installing dependencies..." -ForegroundColor Yellow
    npm install
}

# Compile contracts
Write-Host "`nCompiling contracts..." -ForegroundColor Cyan
npm run compile
if ($LASTEXITCODE -ne 0) {
    Write-Host "✗ Compilation failed!" -ForegroundColor Red
    exit 1
}
Write-Host "✓ Contracts compiled" -ForegroundColor Green

# Check .env
Write-Host "`nChecking configuration..." -ForegroundColor Cyan
if (!(Test-Path ".env")) {
    Write-Host "Creating .env from template..." -ForegroundColor Yellow
    Copy-Item "env\.env.example" ".env"
}

$envContent = Get-Content ".env" -Raw

# Check if PRIVATE_KEY is set
if ($envContent -notmatch 'PRIVATE_KEY=0x[a-fA-F0-9]{64}') {
    Write-Host "`n⚠️  NO PRIVATE KEY CONFIGURED" -ForegroundColor Yellow
    Write-Host "`nYou need a private key with ETH to deploy contracts." -ForegroundColor White
    Write-Host "`nOptions:" -ForegroundColor Cyan
    Write-Host "  1. Generate new deployer account (recommended)" -ForegroundColor White
    Write-Host "  2. Use existing private key" -ForegroundColor White
    Write-Host "  3. Exit and configure manually`n" -ForegroundColor White
    
    $choice = Read-Host "Choose option (1/2/3)"
    
    if ($choice -eq "1") {
        Write-Host "`nGenerating new deployer account..." -ForegroundColor Yellow
        
        # Generate using Node.js
        $pk = node -e "console.log('0x' + require('crypto').randomBytes(32).toString('hex'))"
        $addr = node -e "const ethers = require('ethers'); const w = new ethers.Wallet('$pk'); console.log(w.address)"
        
        Write-Host "✓ Generated!" -ForegroundColor Green
        Write-Host "  Address:     $addr" -ForegroundColor White
        Write-Host "  Private Key: $pk" -ForegroundColor DarkGray
        
        # Update .env
        $envContent = $envContent -replace 'PRIVATE_KEY=.*', "PRIVATE_KEY=$pk"
        $envContent = $envContent -replace 'DEPLOYER_ADDRESS=.*', "DEPLOYER_ADDRESS=$addr"
        $envContent | Set-Content ".env"
        
        Write-Host "`n⚠️  IMPORTANT: FUND THIS ADDRESS WITH ETH" -ForegroundColor Red
        Write-Host "  Address: $addr" -ForegroundColor Yellow
        Write-Host "  Recommended: 1000+ ETH for gas" -ForegroundColor Yellow
        Write-Host "`nFunding options:" -ForegroundColor Cyan
        Write-Host "  • From validator coinbase (has block rewards)" -ForegroundColor White
        Write-Host "  • From MetaMask if you have a funded account" -ForegroundColor White
        Write-Host "  • From exchange wallet" -ForegroundColor White
        Write-Host "`nPress Enter when funded..." -ForegroundColor Yellow
        Read-Host
        
    } elseif ($choice -eq "2") {
        Write-Host "`nEnter private key (with 0x prefix):" -ForegroundColor Yellow
        $pk = Read-Host -AsSecureString
        $pkPlain = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto([System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($pk))
        
        $envContent = $envContent -replace 'PRIVATE_KEY=.*', "PRIVATE_KEY=$pkPlain"
        $envContent | Set-Content ".env"
        
        Write-Host "✓ Private key saved to .env" -ForegroundColor Green
        
    } else {
        Write-Host "`nPlease configure PRIVATE_KEY in .env file and run this script again." -ForegroundColor Yellow
        exit 0
    }
}

# Check balance
Write-Host "`nChecking deployer balance..." -ForegroundColor Cyan
$balanceCheck = node -e @"
const ethers = require('ethers');
const provider = new ethers.providers.JsonRpcProvider('https://rpc.unykorn.org');
require('dotenv').config();
const wallet = new ethers.Wallet(process.env.PRIVATE_KEY, provider);
wallet.getBalance().then(b => {
    console.log('ADDRESS:' + wallet.address);
    console.log('BALANCE:' + ethers.utils.formatEther(b));
}).catch(e => {
    console.log('ERROR:' + e.message);
});
"@

if ($balanceCheck -match 'ADDRESS:(.+)') {
    $deployerAddr = $matches[1]
    Write-Host "  Deployer: $deployerAddr" -ForegroundColor White
}

if ($balanceCheck -match 'BALANCE:(.+)') {
    $balance = [decimal]$matches[1]
    Write-Host "  Balance:  $balance ETH" -ForegroundColor White
    
    if ($balance -lt 1) {
        Write-Host "`n⚠️  WARNING: Balance too low (< 1 ETH)" -ForegroundColor Red
        Write-Host "Deployment will likely fail due to insufficient gas." -ForegroundColor Yellow
        $continue = Read-Host "`nContinue anyway? (y/n)"
        if ($continue -ne 'y') {
            Write-Host "Exiting. Please fund deployer and try again." -ForegroundColor Yellow
            exit 0
        }
    } else {
        Write-Host "✓ Sufficient balance" -ForegroundColor Green
    }
} elseif ($balanceCheck -match 'ERROR:(.+)') {
    Write-Host "✗ Error checking balance: $($matches[1])" -ForegroundColor Red
    Write-Host "RPC may be unavailable or private key invalid" -ForegroundColor Yellow
    exit 1
}

# Final confirmation
Write-Host "`n═══════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "  READY TO DEPLOY" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "`nContracts to deploy:" -ForegroundColor Yellow
Write-Host "  1. SystemConfig" -ForegroundColor White
Write-Host "  2. ComplianceRegistry" -ForegroundColor White  
Write-Host "  3. VaultProofNFT" -ForegroundColor White
Write-Host "  4. CollateralManager" -ForegroundColor White
Write-Host "  5. UnyUSD Stablecoin" -ForegroundColor White
Write-Host "  6. FractionalRWA" -ForegroundColor White
Write-Host "  7. Wire SystemConfig" -ForegroundColor White
Write-Host "  8. XRPL Anchor" -ForegroundColor White
Write-Host "  9. CrossChainBridge" -ForegroundColor White
Write-Host "  10. ComplianceBridge" -ForegroundColor White
Write-Host "`nNetwork: Unykorn Mainnet (Chain ID 1337)" -ForegroundColor Yellow
Write-Host "RPC: https://rpc.unykorn.org" -ForegroundColor Yellow
Write-Host "`nEstimated time: 5-10 minutes" -ForegroundColor Gray
Write-Host "`nThis will create real contracts on your live blockchain.`n" -ForegroundColor White

$confirm = Read-Host "Deploy all contracts now? (yes/no)"
if ($confirm -ne 'yes') {
    Write-Host "`nDeployment cancelled" -ForegroundColor Yellow
    exit 0
}

Write-Host "`n═══════════════════════════════════════════════════" -ForegroundColor Green
Write-Host "  STARTING DEPLOYMENT" -ForegroundColor Green
Write-Host "═══════════════════════════════════════════════════`n" -ForegroundColor Green

# Run deployment
npm run deploy:unykorn

if ($LASTEXITCODE -eq 0) {
    Write-Host "`n═══════════════════════════════════════════════════" -ForegroundColor Green
    Write-Host "  ✓ DEPLOYMENT COMPLETE!" -ForegroundColor Green
    Write-Host "═══════════════════════════════════════════════════`n" -ForegroundColor Green
    
    Write-Host "Contract addresses saved to:" -ForegroundColor Cyan
    Write-Host "  • deployments/1337.json" -ForegroundColor White
    Write-Host "  • .env file" -ForegroundColor White
    
    Write-Host "`nNext steps:" -ForegroundColor Yellow
    Write-Host "  1. Run simulations to test contracts" -ForegroundColor White
    Write-Host "  2. Update explorer with contract addresses" -ForegroundColor White
    Write-Host "  3. Mint first UnyUSD tokens" -ForegroundColor White
    Write-Host "  4. Create first RWA NFTs" -ForegroundColor White
    
} else {
    Write-Host "`n✗ DEPLOYMENT FAILED" -ForegroundColor Red
    Write-Host "Check error messages above" -ForegroundColor Yellow
    exit 1
}
