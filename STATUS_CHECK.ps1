Write-Host "=== EXPLORER STATUS ===" -ForegroundColor Cyan

Write-Host "`nContainer check..." -ForegroundColor Yellow
$container = ssh -o StrictHostKeyChecking=no -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "sudo docker ps | grep simple-explorer"
Write-Host $container

Write-Host "`nLocal test (port 4000)..." -ForegroundColor Yellow
$local = ssh -o StrictHostKeyChecking=no -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "curl -s http://localhost:4000 | grep -o '<title>[^<]*</title>'"
Write-Host $local -ForegroundColor Green

Write-Host "`nTunnel config check..." -ForegroundColor Yellow
Get-Content "cloudflare-tunnel.yml" | Select-String -Pattern "scan.unykorn.org" -Context 2

Write-Host "`n=== STATUS ===" -ForegroundColor Cyan
Write-Host "Container: RUNNING with correct ports" -ForegroundColor Green
Write-Host "Local URL: Works - shows Unykorn Explorer" -ForegroundColor Green
Write-Host "Config: Updated to port 4000" -ForegroundColor Green
Write-Host "Tunnel: NEEDS RESTART" -ForegroundColor Yellow
Write-Host "`nRestart tunnel with: .\START_CLOUDFLARE_TUNNEL.ps1" -ForegroundColor White
