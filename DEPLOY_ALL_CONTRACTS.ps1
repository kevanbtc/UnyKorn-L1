# ============================================
# UNYKORN MAINNET - DEPLOY ALL CONTRACTS
# ============================================

Write-Host "`n=== UNYKORN SMART CONTRACT DEPLOYMENT ===" -ForegroundColor Cyan
Write-Host "Chain ID: 1337 (Unykorn Mainnet)" -ForegroundColor Yellow
Write-Host "RPC: https://rpc.unykorn.org`n" -ForegroundColor Yellow

# Step 1: Check if node_modules exists
if (-not (Test-Path "node_modules")) {
    Write-Host "Installing dependencies..." -ForegroundColor Yellow
    npm install
}

# Step 2: Generate deployer account if needed
Write-Host "`nChecking deployer account..." -ForegroundColor Cyan

$envContent = Get-Content .env -ErrorAction SilentlyContinue
if (-not $envContent -or -not ($envContent -match 'PRIVATE_KEY=0x[a-fA-F0-9]{64}')) {
    Write-Host "Generating new deployer account..." -ForegroundColor Yellow
    
    # Generate a new private key using Node.js
    $privateKey = node -e "console.log('0x' + require('crypto').randomBytes(32).toString('hex'))"
    
    # Get the address
    $address = node -e "const ethers = require('ethers'); const wallet = new ethers.Wallet('$privateKey'); console.log(wallet.address)"
    
    Write-Host "✓ New Deployer Account Generated" -ForegroundColor Green
    Write-Host "  Address: $address" -ForegroundColor White
    Write-Host "  Private Key: $privateKey" -ForegroundColor DarkGray
    
    # Update .env file
    if (Test-Path .env) {
        $content = Get-Content .env
        $content = $content -replace 'PRIVATE_KEY=.*', "PRIVATE_KEY=$privateKey"
        $content | Set-Content .env
    } else {
        Copy-Item "env\.env.example" .env
        $content = Get-Content .env
        $content = $content -replace 'PRIVATE_KEY=.*', "PRIVATE_KEY=$privateKey"
        $content | Set-Content .env
    }
    
    # Fund the deployer account from validator
    Write-Host "`nFunding deployer account with 1000 ETH..." -ForegroundColor Yellow
    
    # Get validator's coinbase address
    $validatorAddress = "0xE3d8fC8CD90dc851F49Af7808a85703988F83641"
    
    Write-Host "⚠️  MANUAL STEP REQUIRED:" -ForegroundColor Red
    Write-Host "On your validator (3.226.97.70), run this command:" -ForegroundColor White
    Write-Host ""
    Write-Host "docker exec -it besu-validator besu --data-path=/data public-key export-address" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Then send ETH to deployer: $address" -ForegroundColor White
    Write-Host ""
    Read-Host "Press Enter when funded (or Ctrl+C to exit)"
    
} else {
    Write-Host "✓ Deployer account configured in .env" -ForegroundColor Green
    
    # Extract and show address
    $pkLine = $envContent | Where-Object { $_ -match 'PRIVATE_KEY=' }
    $pk = ($pkLine -split '=')[1].Trim()
    $address = node -e "const ethers = require('ethers'); const wallet = new ethers.Wallet('$pk'); console.log(wallet.address)"
    Write-Host "  Address: $address" -ForegroundColor White
}

# Step 3: Check balance
Write-Host "`nChecking deployer balance..." -ForegroundColor Cyan
$balance = node -e @"
const ethers = require('ethers');
const provider = new ethers.providers.JsonRpcProvider('https://rpc.unykorn.org');
const pk = process.env.PRIVATE_KEY || '$pk';
const wallet = new ethers.Wallet(pk, provider);
wallet.getBalance().then(b => console.log(ethers.utils.formatEther(b)));
"@

Write-Host "Balance: $balance ETH" -ForegroundColor White

if ([decimal]$balance -lt 10) {
    Write-Host "⚠️  WARNING: Low balance (< 10 ETH). Deployment may fail." -ForegroundColor Red
    $continue = Read-Host "Continue anyway? (y/n)"
    if ($continue -ne 'y') {
        exit
    }
}

# Step 4: Compile contracts
Write-Host "`nCompiling contracts..." -ForegroundColor Cyan
npm run compile
if ($LASTEXITCODE -ne 0) {
    Write-Host "✗ Compilation failed!" -ForegroundColor Red
    exit 1
}
Write-Host "✓ Contracts compiled successfully" -ForegroundColor Green

# Step 5: Deploy contracts
Write-Host "`n=== DEPLOYING CONTRACTS TO UNYKORN MAINNET ===" -ForegroundColor Cyan
Write-Host "This will deploy:" -ForegroundColor Yellow
Write-Host "  1. SystemConfig" -ForegroundColor White
Write-Host "  2. ComplianceRegistry" -ForegroundColor White
Write-Host "  3. VaultProofNFT (ERC-721)" -ForegroundColor White
Write-Host "  4. CollateralManager" -ForegroundColor White
Write-Host "  5. UnyUSD Stablecoin (ERC-20)" -ForegroundColor White
Write-Host "  6. FractionalRWA (ERC-1155)" -ForegroundColor White
Write-Host "  7. XRPL Anchor" -ForegroundColor White
Write-Host "  8. CrossChainBridge" -ForegroundColor White
Write-Host "  9. ComplianceBridge" -ForegroundColor White
Write-Host "  10. Wire SystemConfig`n" -ForegroundColor White

$confirm = Read-Host "Deploy all contracts? (y/n)"
if ($confirm -ne 'y') {
    Write-Host "Deployment cancelled" -ForegroundColor Yellow
    exit
}

Write-Host "`nStarting deployment..." -ForegroundColor Green

# Deploy using Hardhat
npm run deploy:unykorn

if ($LASTEXITCODE -eq 0) {
    Write-Host "`n✓ ALL CONTRACTS DEPLOYED SUCCESSFULLY!" -ForegroundColor Green
    Write-Host "`nDeployment addresses saved to:" -ForegroundColor Cyan
    Write-Host "  - .env file" -ForegroundColor White
    Write-Host "  - deployments/ folder" -ForegroundColor White
    
    Write-Host "`nNext steps:" -ForegroundColor Yellow
    Write-Host "  1. Verify contracts: npm run verify:unykorn" -ForegroundColor White
    Write-Host "  2. Update explorer with contract addresses" -ForegroundColor White
    Write-Host "  3. Run simulations: npm run simulate:flow" -ForegroundColor White
    
    Write-Host "`n=== DEPLOYMENT COMPLETE ===" -ForegroundColor Green
} else {
    Write-Host "`n✗ DEPLOYMENT FAILED!" -ForegroundColor Red
    Write-Host "Check error messages above for details" -ForegroundColor Yellow
    exit 1
}
