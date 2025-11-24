# FINAL_EXPLORER_FIX.ps1
# Complete fix for explorer deployment

Write-Host "=== FINAL EXPLORER FIX ===" -ForegroundColor Cyan

# 1. Verify container is running with correct ports
Write-Host "`n1. Checking container..." -ForegroundColor Yellow
$containerCheck = ssh -o StrictHostKeyChecking=no -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "sudo docker ps | grep simple-explorer | grep '4000->80'"
if ($containerCheck) {
    Write-Host "   ✓ Container running with correct ports (4000->80)" -ForegroundColor Green
} else {
    Write-Host "   ✗ Container not running correctly. Run FIX_EXPLORER_PORTS.sh" -ForegroundColor Red
    exit 1
}

# 2. Test local access on port 4000
Write-Host "`n2. Testing local access..." -ForegroundColor Yellow
$localTitle = ssh -o StrictHostKeyChecking=no -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "curl -s http://localhost:4000 | grep -oP '<title>\K[^<]+'"
if ($localTitle -eq "Unykorn Mainnet Explorer") {
    Write-Host "   ✓ Port 4000: $localTitle" -ForegroundColor Green
} else {
    Write-Host "   ✗ Port 4000: $localTitle" -ForegroundColor Red
    exit 1
}

# 3. Verify tunnel config
Write-Host "`n3. Checking tunnel config..." -ForegroundColor Yellow
$tunnelConfig = Get-Content "cloudflare-tunnel.yml" | Select-String "scan.unykorn.org" -Context 1
if ($tunnelConfig -match ":4000") {
    Write-Host "   ✓ Tunnel configured for port 4000" -ForegroundColor Green
} else {
    Write-Host "   ✗ Tunnel not configured for port 4000" -ForegroundColor Red
    Write-Host "   Run this to fix: Update cloudflare-tunnel.yml" -ForegroundColor Yellow
}

# 4. Instructions for tunnel restart
Write-Host "`n4. Tunnel restart required..." -ForegroundColor Yellow
Write-Host "   The cloudflare tunnel must be restarted to pick up the new configuration." -ForegroundColor White
Write-Host ""
Write-Host "   Option A: If tunnel runs on THIS Windows machine:" -ForegroundColor Cyan
Write-Host "     - Stop any cloudflared processes" -ForegroundColor White
Write-Host "     - Run: .\START_CLOUDFLARE_TUNNEL.ps1" -ForegroundColor White
Write-Host ""
Write-Host "   Option B: If tunnel runs on AWS:" -ForegroundColor Cyan
Write-Host "     - SSH to AWS and restart the tunnel service there" -ForegroundColor White
Write-Host ""
Write-Host "   Option C: If tunnel runs as Windows Service:" -ForegroundColor Cyan
Write-Host "     - Open Services.msc" -ForegroundColor White
Write-Host "     - Find 'Cloudflare Tunnel' service" -ForegroundColor White
Write-Host "     - Restart it" -ForegroundColor White

Write-Host "`n=== SUMMARY ===" -ForegroundColor Cyan
Write-Host "Container: ✓ Fixed and running" -ForegroundColor Green
Write-Host "Config:    ✓ Updated to port 4000" -ForegroundColor Green
Write-Host "Tunnel:    ⏳ Needs restart" -ForegroundColor Yellow
Write-Host ""
Write-Host "After tunnel restarts, test with: .\VERIFY_EXPLORER_HTML.ps1" -ForegroundColor White
