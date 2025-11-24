Write-Host "=== PORT DIAGNOSTICS ===" -ForegroundColor Cyan

Write-Host "`nChecking AWS instance ports..." -ForegroundColor Yellow

$sshKey = "C:\Users\Kevan\donk x\donkx-fastrun.pem"
$sshHost = "ubuntu@3.226.97.70"

# Port 80
$port80 = & ssh -o StrictHostKeyChecking=no -i $sshKey $sshHost "curl -s http://localhost:80 | grep -oP '<title>\K[^<]+' 2>&1 || echo 'NO_RESPONSE'"
Write-Host "Port 80:   $port80" -ForegroundColor $(if ($port80 -match "Otterscan") {"Red"} else {"Gray"})

# Port 4000
$port4000 = & ssh -o StrictHostKeyChecking=no -i $sshKey $sshHost "curl -s http://localhost:4000 | grep -oP '<title>\K[^<]+'"
Write-Host "Port 4000: $port4000" -ForegroundColor $(if ($port4000 -match "Unykorn") {"Green"} else {"Red"})

Write-Host "`n=== SOLUTION ===" -ForegroundColor Cyan
Write-Host "The Cloudflare tunnel config has been updated to point to port 4000" -ForegroundColor White
Write-Host "but the tunnel needs to be restarted for changes to take effect." -ForegroundColor Yellow
Write-Host "`nIf tunnel is running on THIS machine: Restart it manually" -ForegroundColor White
Write-Host "If tunnel is running on AWS: Run START_CLOUDFLARE_TUNNEL.ps1 there" -ForegroundColor White
