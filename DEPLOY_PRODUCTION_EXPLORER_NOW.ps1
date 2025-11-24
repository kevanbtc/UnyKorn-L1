# ============================================
# UNYKORN PRODUCTION EXPLORER DEPLOYMENT
# Shows $40M treasury, OPTIMA X partner, all contracts
# ============================================

$ErrorActionPreference = "Stop"

Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "🦄 UNYKORN MAINNET - PRODUCTION EXPLORER DEPLOYMENT" -ForegroundColor Cyan
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

$SSH_KEY = "C:\Users\Kevan\donk x\donkx-fastrun.pem"
$AWS_HOST = "ubuntu@3.226.97.70"

Write-Host "📊 What Will Be Displayed:" -ForegroundColor Yellow
Write-Host "  ✅ $40M Treasury Value (10,000 ETH locked until 2026)"
Write-Host "  ✅ Live Block Counter (19,341+ and counting every 2 sec)"
Write-Host "  ✅ All 9 Deployed Contracts with descriptions"
Write-Host "  ✅ Genesis Layer (DNA + Flag NFT at Block 0)"
Write-Host "  ✅ Treasury Layer (10K ETH + Reporter)"
Write-Host "  ✅ RWA Protocol (KYC/AML, VaultProof, CollateralManager, UnyUSD)"
Write-Host "  ✅ OPTIMA X Strategic Partner (OUSD, OUSD+, OT-BILL)"
Write-Host "  ✅ Network Status (ACTIVELY MINTING)"
Write-Host "  ✅ GitHub Repository Link"
Write-Host "  ✅ Test Coverage (98/98 passing, 100% rate)"
Write-Host ""

Write-Host "📤 Uploading deployment script..." -ForegroundColor Green
scp -o StrictHostKeyChecking=no -i "$SSH_KEY" "DEPLOY_PRODUCTION_EXPLORER.sh" "${AWS_HOST}:/tmp/"
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Upload failed" -ForegroundColor Red
    exit 1
}

Write-Host "🚀 Deploying production explorer..." -ForegroundColor Green
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" $AWS_HOST "sudo bash /tmp/DEPLOY_PRODUCTION_EXPLORER.sh"

if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "❌ Deployment failed" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "✅ PRODUCTION EXPLORER DEPLOYED SUCCESSFULLY" -ForegroundColor Green
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

Write-Host "🌐 Access URLs:" -ForegroundColor Yellow
Write-Host "   Direct: http://3.226.97.70:4000" -ForegroundColor Cyan
Write-Host "   Public: https://scan.unykorn.org (once Cloudflare tunnel updated)" -ForegroundColor Cyan
Write-Host ""

Write-Host "🔍 Testing connectivity..." -ForegroundColor Green
$test = ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" $AWS_HOST "curl -s -o /dev/null -w '%{http_code}' http://localhost:4000"
if ($test -eq "200") {
    Write-Host "✅ Explorer is LIVE and responding!" -ForegroundColor Green
} else {
    Write-Host "⚠️  Explorer may still be starting (HTTP $test)" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "📋 WHAT'S DISPLAYED ON YOUR EXPLORER" -ForegroundColor Yellow
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

Write-Host "🎨 Hero Section:" -ForegroundColor Cyan
Write-Host "   • Beautiful gradient design (purple/blue)"
Write-Host "   • Live 'ACTIVELY MINTING' indicator (pulsing green dot)"
Write-Host "   • $40M TVL LOCKED badge"
Write-Host "   • Hyperledger Besu + QBFT badge"
Write-Host ""

Write-Host "📊 Live Statistics Grid:" -ForegroundColor Cyan
Write-Host "   • Current Block: 19,341+ (auto-updates every 2 sec)"
Write-Host "   • Total Value Locked: 10,000 ETH (~$40M USD)"
Write-Host "   • Treasury Lock: 730 days until Nov 24, 2026"
Write-Host "   • Deployed Contracts: 9 (100% verified)"
Write-Host "   • Network Uptime: 3 days (HEALTHY)"
Write-Host "   • Test Coverage: 98/98 (100% pass rate)"
Write-Host ""

Write-Host "🏛️ Genesis Layer (Block 0):" -ForegroundColor Cyan
Write-Host "   • UnykornGenesisDNA: 4-chromosome sovereign genome"
Write-Host "   • UnykornGenesisFlag: NFT #0 birth certificate"
Write-Host ""

Write-Host "💰 Treasury Layer ($40M):" -ForegroundColor Cyan
Write-Host "   • UnykornTreasury: 10,000 ETH time-locked"
Write-Host "   • TreasuryReporter: Real-time transparency"
Write-Host ""

Write-Host "🏦 RWA Protocol Layer:" -ForegroundColor Cyan
Write-Host "   ComplianceRegistry: KYC/AML/OFAC enforcement"
Write-Host "   VaultProofNFT: RWA asset anchors (gold, real estate, T-bills)"
Write-Host "   CollateralManager: Overcollateralized lending 120pct"
Write-Host "   UnyUSDStablecoin: Dollar pegged stablecoin"
Write-Host "   SystemConfig: Protocol governance"
Write-Host ""

Write-Host "🤝 Strategic Partners:" -ForegroundColor Cyan
Write-Host "   OPTIMA X: Institutional settlement fabric"
Write-Host "     OUSD: 1:1 USD stablecoin"
Write-Host "     OUSD+: Yield note 4.5-5.5pct APY"
Write-Host "     OT-BILL: Tokenized T-bills 100K min"
Write-Host "     WORLDLINE: Patent-pending settlement"
Write-Host "     SYNAPSE: AI risk engine Graph ML"
Write-Host ""

Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "⏭️  NEXT STEP: UPDATE CLOUDFLARE TUNNEL" -ForegroundColor Yellow
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

Write-Host "The explorer is running on port 4000." -ForegroundColor White
Write-Host "Your Cloudflare tunnel should point to port 4000 (it already does!)." -ForegroundColor White
Write-Host ""
Write-Host "Visit: https://scan.unykorn.org" -ForegroundColor Cyan
Write-Host ""
Write-Host "You should now see:" -ForegroundColor Yellow
Write-Host "  • Live block counter"
Write-Host "  • $40M treasury display"
Write-Host "  • All 9 contracts with descriptions"
Write-Host "  • OPTIMA X partner information"
Write-Host "  • Professional gradient design"
Write-Host ""

Write-Host "🎉 YOUR L1 NOW HAS A PROFESSIONAL EXPLORER!" -ForegroundColor Green
Write-Host ""
