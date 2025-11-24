# ============================================
# MODE: AFFECTS EXPLORER UI (NOT CHAIN)
# DESCRIPTION: Deploy professional Blockscout (Polygonscan/Etherscan level)
# DANGER LEVEL: LOW (only affects explorer, not blockchain)
# ============================================

$ErrorActionPreference = "Stop"

Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "🦄 UNYKORN MAINNET - PROFESSIONAL BLOCKSCOUT DEPLOYMENT" -ForegroundColor Cyan
Write-Host "     (Polygonscan/Etherscan Production-Grade)" -ForegroundColor Cyan
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

$SSH_KEY = "C:\Users\Kevan\donk x\donkx-fastrun.pem"
$AWS_HOST = "ubuntu@3.226.97.70"

Write-Host "🎨 Professional Features:" -ForegroundColor Yellow
Write-Host "  ✅ Polygonscan/Etherscan-level UI design"
Write-Host "  ✅ Advanced charts & analytics"
Write-Host "  ✅ Token holder tracking & transfers"
Write-Host "  ✅ Contract verification (Solidity + Vyper)"
Write-Host "  ✅ Contract visualization (Sol2UML diagrams)"
Write-Host "  ✅ Function signature decoding"
Write-Host "  ✅ API v1 + v2 for dApp integration"
Write-Host "  ✅ WebSocket real-time updates"
Write-Host "  ✅ Sourcify integration"
Write-Host "  ✅ Production reverse proxy (Nginx)"
Write-Host "  ✅ Custom branding & theming"
Write-Host ""

Write-Host "📤 Uploading deployment script..." -ForegroundColor Green
scp -o StrictHostKeyChecking=no -i "$SSH_KEY" "DEPLOY_PROFESSIONAL_BLOCKSCOUT.sh" "${AWS_HOST}:/tmp/"
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Upload failed" -ForegroundColor Red
    exit 1
}
Write-Host "✅ Upload complete" -ForegroundColor Green
Write-Host ""

Write-Host "🚀 Executing deployment (this takes 5-10 minutes)..." -ForegroundColor Green
Write-Host "    • Stopping old services" -ForegroundColor Gray
Write-Host "    • Pulling production images" -ForegroundColor Gray
Write-Host "    • Starting 8 microservices" -ForegroundColor Gray
Write-Host "    • Configuring Nginx proxy" -ForegroundColor Gray
Write-Host "    • Initializing databases" -ForegroundColor Gray
Write-Host ""

ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" $AWS_HOST "sudo bash /tmp/DEPLOY_PROFESSIONAL_BLOCKSCOUT.sh"

if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "❌ Deployment encountered issues" -ForegroundColor Red
    Write-Host ""
    Write-Host "📋 Troubleshooting commands:" -ForegroundColor Yellow
    Write-Host "  ssh -i `"$SSH_KEY`" $AWS_HOST `"sudo docker logs blockscout-backend`"" -ForegroundColor Gray
    Write-Host "  ssh -i `"$SSH_KEY`" $AWS_HOST `"sudo docker logs blockscout-frontend`"" -ForegroundColor Gray
    Write-Host "  ssh -i `"$SSH_KEY`" $AWS_HOST `"cd /root/blockscout && sudo docker compose ps`"" -ForegroundColor Gray
    exit 1
}

Write-Host ""
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "✅ PROFESSIONAL BLOCKSCOUT DEPLOYED SUCCESSFULLY" -ForegroundColor Green
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

Write-Host "🌐 Access URLs:" -ForegroundColor Yellow
Write-Host "  Production (Nginx):  http://3.226.97.70:80" -ForegroundColor White
Write-Host "  Frontend Direct:     http://3.226.97.70:3000" -ForegroundColor White
Write-Host "  Backend API:         http://3.226.97.70:4000/api" -ForegroundColor White
Write-Host "  Stats API:           http://3.226.97.70:8080" -ForegroundColor White
Write-Host "  Public URL:          https://scan.unykorn.org (after tunnel update)" -ForegroundColor Cyan
Write-Host ""

Write-Host "📊 Service Status:" -ForegroundColor Yellow
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" $AWS_HOST "cd /root/blockscout && sudo docker compose ps"
Write-Host ""

Write-Host "🔍 Quick Health Check:" -ForegroundColor Yellow
Write-Host "  Testing Nginx proxy..."
$nginxTest = ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" $AWS_HOST "curl -s -o /dev/null -w '%{http_code}' http://localhost:80"
if ($nginxTest -eq "200") {
    Write-Host "  ✅ Nginx responding" -ForegroundColor Green
} else {
    Write-Host "  ⚠️  Nginx not ready (containers may still be starting)" -ForegroundColor Yellow
}

Write-Host "  Testing backend API..."
$backendTest = ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" $AWS_HOST "curl -s -o /dev/null -w '%{http_code}' http://localhost:4000/api"
if ($backendTest -match "^(200|404)$") {
    Write-Host "  ✅ Backend API responding" -ForegroundColor Green
} else {
    Write-Host "  ⚠️  Backend API not ready (may still be initializing database)" -ForegroundColor Yellow
}
Write-Host ""

Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "📋 WHAT YOU GET - PROFESSIONAL FEATURES" -ForegroundColor Yellow
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

Write-Host "🎨 UI/UX (Polygonscan-level):" -ForegroundColor Cyan
Write-Host "  • Modern gradient hero section"
Write-Host "  • Real-time block explorer with live updates"
Write-Host "  • Transaction list with decoded functions"
Write-Host "  • Address pages with balance & token holdings"
Write-Host "  • Token pages with holder statistics"
Write-Host "  • Contract pages with source code & ABI"
Write-Host "  • Search bar with smart suggestions"
Write-Host ""

Write-Host "📊 Analytics & Charts:" -ForegroundColor Cyan
Write-Host "  • Daily transactions chart"
Write-Host "  • Network statistics (TPS, gas, block time)"
Write-Host "  • Token holder distribution"
Write-Host "  • Transaction volume trends"
Write-Host ""

Write-Host "🔧 Developer Tools:" -ForegroundColor Cyan
Write-Host "  • Contract verification UI (Solidity/Vyper)"
Write-Host "  • Contract interaction (read/write functions)"
Write-Host "  • ABI decoder for transactions"
Write-Host "  • Event logs with decoded parameters"
Write-Host "  • API v1 & v2 endpoints"
Write-Host "  • WebSocket subscriptions"
Write-Host "  • Remix IDE integration"
Write-Host ""

Write-Host "🦄 Unykorn RWA Features:" -ForegroundColor Cyan
Write-Host "  • Genesis contracts visible (DNA + Flag NFT)"
Write-Host "  • Treasury dashboard (10,000 ETH locked)"
Write-Host "  • Compliance registry queries"
Write-Host "  • VaultProof NFT tracking"
Write-Host "  • UnyUSD stablecoin analytics"
Write-Host "  • CollateralManager positions"
Write-Host ""

Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "⏭️  NEXT STEPS" -ForegroundColor Yellow
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

Write-Host "1️⃣  Wait for Indexing (15-30 minutes):" -ForegroundColor Yellow
Write-Host "    • 18,000+ blocks to process"
Write-Host "    • All contracts will appear automatically"
Write-Host "    • Monitor: ssh $AWS_HOST 'sudo docker logs blockscout-backend -f'" -ForegroundColor Gray
Write-Host ""

Write-Host "2️⃣  Update Cloudflare Tunnel:" -ForegroundColor Yellow
Write-Host "    • Open: cloudflare-tunnel.yml" -ForegroundColor Gray
Write-Host "    • Change scan.unykorn.org service from port 4000 to port 80" -ForegroundColor Gray
Write-Host "    • Restart tunnel: .\START_CLOUDFLARE_TUNNEL.ps1" -ForegroundColor Gray
Write-Host ""

Write-Host "3️⃣  Verify Contracts (Optional):" -ForegroundColor Yellow
Write-Host "    • Visit https://scan.unykorn.org once tunnel updated"
Write-Host "    • Navigate to each contract address"
Write-Host "    • Use 'Verify & Publish' to upload source code"
Write-Host "    • Source files in: rwa-deployment/artifacts/ and genesis-deployment/artifacts/" -ForegroundColor Gray
Write-Host ""

Write-Host "4️⃣  Test Professional Features:" -ForegroundColor Yellow
Write-Host "    • Check homepage charts & stats"
Write-Host "    • Search for contracts by address"
Write-Host "    • View transaction history"
Write-Host "    • Test contract interaction"
Write-Host "    • Use API endpoints for dApp integration"
Write-Host ""

Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "🎉 YOUR L1 NOW HAS A WORLD-CLASS EXPLORER!" -ForegroundColor Green
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

Write-Host "📚 API Documentation: https://scan.unykorn.org/api-docs" -ForegroundColor Cyan
Write-Host "🔍 Monitor Indexing: ssh $AWS_HOST 'sudo docker logs blockscout-backend -f | grep -i block'" -ForegroundColor Cyan
Write-Host "🛠️  Service Status: ssh $AWS_HOST 'cd /root/blockscout && sudo docker compose ps'" -ForegroundColor Cyan
Write-Host ""
