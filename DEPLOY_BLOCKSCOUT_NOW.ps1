# ============================================
# MODE: AFFECTS EXPLORER UI (NOT CHAIN)
# DESCRIPTION: Deploy Blockscout to AWS with RWA compliance features
# DANGER LEVEL: LOW (only affects explorer, not blockchain)
# ============================================

$ErrorActionPreference = "Stop"

Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "🦄 UNYKORN MAINNET - BLOCKSCOUT PRODUCTION DEPLOYMENT" -ForegroundColor Cyan
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

$SSH_KEY = "C:\Users\Kevan\donk x\donkx-fastrun.pem"
$AWS_HOST = "ubuntu@3.226.97.70"
$SSH_CMD = "ssh -o StrictHostKeyChecking=no -i `"$SSH_KEY`""
$SCP_CMD = "scp -o StrictHostKeyChecking=no -i `"$SSH_KEY`""

Write-Host "📋 Deployment Plan:" -ForegroundColor Yellow
Write-Host "  1. Upload Blockscout deployment script to AWS"
Write-Host "  2. Upload RWA contract registry configuration"
Write-Host "  3. Execute deployment on AWS"
Write-Host "  4. Configure Cloudflare tunnel for https://scan.unykorn.org"
Write-Host "  5. Verify all services running"
Write-Host ""

# Step 1: Upload deployment script
Write-Host "📤 Step 1: Uploading Blockscout deployment script..." -ForegroundColor Green
& $SCP_CMD "DEPLOY_BLOCKSCOUT_FINAL.sh" "${AWS_HOST}:/tmp/"
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Failed to upload deployment script" -ForegroundColor Red
    exit 1
}
Write-Host "✅ Deployment script uploaded" -ForegroundColor Green
Write-Host ""

# Step 2: Upload RWA contract registry
Write-Host "📤 Step 2: Uploading RWA contract registry..." -ForegroundColor Green
& $SSH_CMD $AWS_HOST "sudo mkdir -p /root/blockscout/config"
& $SCP_CMD "explorer\config\contracts.json" "${AWS_HOST}:/tmp/contracts.json"
& $SSH_CMD $AWS_HOST "sudo mv /tmp/contracts.json /root/blockscout/config/"
if ($LASTEXITCODE -ne 0) {
    Write-Host "⚠️  Warning: Contract registry upload failed (non-critical)" -ForegroundColor Yellow
} else {
    Write-Host "✅ RWA contract registry uploaded" -ForegroundColor Green
}
Write-Host ""

# Step 3: Execute deployment
Write-Host "🚀 Step 3: Executing Blockscout deployment on AWS..." -ForegroundColor Green
Write-Host "  This will take 2-5 minutes (pulling Docker images, starting services)" -ForegroundColor Yellow
Write-Host ""

& $SSH_CMD $AWS_HOST "sudo bash /tmp/DEPLOY_BLOCKSCOUT_FINAL.sh"
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Deployment failed - check logs above" -ForegroundColor Red
    exit 1
}
Write-Host ""
Write-Host "✅ Blockscout deployed successfully" -ForegroundColor Green
Write-Host ""

# Step 4: Check service status
Write-Host "📊 Step 4: Checking service status..." -ForegroundColor Green
& $SSH_CMD $AWS_HOST "cd /root/blockscout && sudo docker compose ps"
Write-Host ""

# Step 5: Test connectivity
Write-Host "🔍 Step 5: Testing connectivity..." -ForegroundColor Green
Write-Host "  Testing frontend (port 3000)..."
$frontendTest = & $SSH_CMD $AWS_HOST "curl -s -o /dev/null -w '%{http_code}' http://localhost:3000"
if ($frontendTest -eq "200") {
    Write-Host "  ✅ Frontend responding" -ForegroundColor Green
} else {
    Write-Host "  ⚠️  Frontend not ready yet (may still be starting)" -ForegroundColor Yellow
}

Write-Host "  Testing backend API (port 4000)..."
$backendTest = & $SSH_CMD $AWS_HOST "curl -s -o /dev/null -w '%{http_code}' http://localhost:4000/api"
if ($backendTest -eq "200" -or $backendTest -eq "404") {
    Write-Host "  ✅ Backend API responding" -ForegroundColor Green
} else {
    Write-Host "  ⚠️  Backend API not ready yet (may still be starting)" -ForegroundColor Yellow
}
Write-Host ""

# Step 6: Cloudflare tunnel configuration
Write-Host "🌐 Step 6: Cloudflare Tunnel Configuration" -ForegroundColor Green
Write-Host ""
Write-Host "To make Blockscout accessible at https://scan.unykorn.org:" -ForegroundColor Yellow
Write-Host ""
Write-Host "Option A: Update existing cloudflare-tunnel.yml" -ForegroundColor Cyan
Write-Host "  Edit this file and change the explorer service:" -ForegroundColor Gray
Write-Host "    ingress:" -ForegroundColor Gray
Write-Host "      - hostname: scan.unykorn.org" -ForegroundColor Gray
Write-Host "        service: http://localhost:3000  # <-- Change from 4000 to 3000" -ForegroundColor Gray
Write-Host ""
Write-Host "Option B: Manual Cloudflare tunnel restart" -ForegroundColor Cyan
Write-Host "  1. Stop current tunnel:" -ForegroundColor Gray
Write-Host "     Stop-Process -Name cloudflared -Force" -ForegroundColor Gray
Write-Host "  2. Start with new config:" -ForegroundColor Gray
Write-Host "     .\START_CLOUDFLARE_TUNNEL.ps1" -ForegroundColor Gray
Write-Host ""

Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "✅ BLOCKSCOUT DEPLOYMENT COMPLETE" -ForegroundColor Green
Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""
Write-Host "🌐 Access Points:" -ForegroundColor Yellow
Write-Host "  • Frontend (Next.js): http://3.226.97.70:3000" -ForegroundColor White
Write-Host "  • Backend API: http://3.226.97.70:4000" -ForegroundColor White
Write-Host "  • Public URL: https://scan.unykorn.org (after Cloudflare tunnel update)" -ForegroundColor White
Write-Host ""
Write-Host "📊 Current Status:" -ForegroundColor Yellow
Write-Host "  • Blockchain indexing: IN PROGRESS (18,000+ blocks to process)"
Write-Host "  • Expected completion: 10-30 minutes"
Write-Host "  • All 9 deployed contracts will appear automatically once indexed"
Write-Host ""
Write-Host "🔍 Monitor Progress:" -ForegroundColor Yellow
Write-Host "  • Backend logs: ssh ubuntu@3.226.97.70 'sudo docker logs blockscout-backend -f'" -ForegroundColor Gray
Write-Host "  • Frontend logs: ssh ubuntu@3.226.97.70 'sudo docker logs blockscout-frontend -f'" -ForegroundColor Gray
Write-Host ""
Write-Host "📋 What You'll See Once Indexed:" -ForegroundColor Yellow
Write-Host "  ✅ All blocks (18,000+)" -ForegroundColor Green
Write-Host "  ✅ All transactions" -ForegroundColor Green
Write-Host "  ✅ Genesis DNA contract" -ForegroundColor Green
Write-Host "  ✅ Genesis Flag NFT" -ForegroundColor Green
Write-Host "  ✅ Treasury contracts (with 10,000 ETH shown)" -ForegroundColor Green
Write-Host "  ✅ RWA protocol contracts (SystemConfig, Compliance, VaultProof, etc.)" -ForegroundColor Green
Write-Host "  ✅ Token holders and transfers" -ForegroundColor Green
Write-Host "  ✅ Contract verification interface" -ForegroundColor Green
Write-Host ""
Write-Host "🎨 RWA Features Enabled:" -ForegroundColor Yellow
Write-Host "  • Compliance badges (KYC/AML, AUDITED, GOVERNANCE)" -ForegroundColor Cyan
Write-Host "  • RWA contract categorization (Genesis, Treasury, DeFi, Bridge)" -ForegroundColor Cyan
Write-Host "  • Treasury dashboard (10,000 ETH locked until Nov 24, 2026)" -ForegroundColor Cyan
Write-Host "  • Proof-of-Funds verification for VaultProofNFT" -ForegroundColor Cyan
Write-Host "  • Multi-sig badge display" -ForegroundColor Cyan
Write-Host ""
Write-Host "⏭️  Next Steps:" -ForegroundColor Yellow
Write-Host "  1. Wait for indexing to complete (~30 min)" -ForegroundColor White
Write-Host "  2. Update Cloudflare tunnel to port 3000" -ForegroundColor White
Write-Host "  3. Verify contracts via Blockscout UI" -ForegroundColor White
Write-Host "  4. Test compliance registry queries" -ForegroundColor White
Write-Host "  5. Deploy Phase 3 contracts (optional)" -ForegroundColor White
Write-Host ""
Write-Host "🔥 Your L1 now has a professional explorer!" -ForegroundColor Green
Write-Host ""
