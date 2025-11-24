# DEPLOY BLOCKSCOUT TO UNYKORN VALIDATOR
# Automated deployment of Blockscout explorer on the running validator
# Handles: SSH upload, remote execution, health check, and tunnel routing

param(
    [string]$ValidatorIP = "3.226.97.70",
    [string]$SSHKeyPath = "C:\Users\Kevan\donk x\donkx-fastrun.pem",
    [string]$TunnelName = "unykorn-mainnet"
)

Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "   UNYKORN BLOCKSCOUT DEPLOYMENT" -ForegroundColor Cyan
Write-Host "   Deploying explorer to scan.unykorn.org" -ForegroundColor Cyan
Write-Host "============================================================`n" -ForegroundColor Cyan

# Verify SSH key exists
if (-not (Test-Path $SSHKeyPath)) {
    Write-Host "[ERROR] SSH key not found: $SSHKeyPath" -ForegroundColor Red
    exit 1
}

# Verify deployment script exists
$deployScript = Join-Path $PSScriptRoot "DEPLOY_BLOCKSCOUT.sh"
if (-not (Test-Path $deployScript)) {
    Write-Host "[ERROR] DEPLOY_BLOCKSCOUT.sh not found" -ForegroundColor Red
    exit 1
}

Write-Host "[OK] SSH key found" -ForegroundColor Green
Write-Host "[OK] Deployment script found`n" -ForegroundColor Green

# Test connectivity
Write-Host "[STEP 1/5] Testing validator connectivity..." -ForegroundColor Yellow
$pingTest = Test-Connection -ComputerName $ValidatorIP -Count 1 -Quiet

if (-not $pingTest) {
    Write-Host "  [WARN] Validator not responding to ping (may be normal if ICMP disabled)" -ForegroundColor Yellow
} else {
    Write-Host "  [OK] Validator responding`n" -ForegroundColor Green
}

# Upload deployment script
Write-Host "[STEP 2/5] Uploading DEPLOY_BLOCKSCOUT.sh to validator..." -ForegroundColor Yellow

# Use scp.exe directly to avoid quote escaping issues
$scpResult = & scp -o StrictHostKeyChecking=no -i $SSHKeyPath $deployScript "ubuntu@${ValidatorIP}:/tmp/DEPLOY_BLOCKSCOUT.sh" 2>&1

if ($LASTEXITCODE -ne 0) {
    Write-Host "  [ERROR] SCP failed: $scpResult" -ForegroundColor Red
    Write-Host "  Check SSH key permissions and network connectivity`n" -ForegroundColor Yellow
    exit 1
}

Write-Host "  [OK] Upload successful`n" -ForegroundColor Green

# Execute deployment
Write-Host "[STEP 3/5] Running Blockscout installer on validator..." -ForegroundColor Yellow
Write-Host "  This may take 5-10 minutes (Docker pulls + DB setup)..." -ForegroundColor Gray

# Use ssh.exe directly to avoid quote escaping issues
$sshResult = & ssh -o StrictHostKeyChecking=no -i $SSHKeyPath ubuntu@$ValidatorIP "chmod +x /tmp/DEPLOY_BLOCKSCOUT.sh && sudo bash /tmp/DEPLOY_BLOCKSCOUT.sh" 2>&1

Write-Host "`n  Deployment output:" -ForegroundColor Gray
Write-Host "  ----------------------------------------" -ForegroundColor DarkGray
Write-Host $sshResult -ForegroundColor DarkGray
Write-Host "  ----------------------------------------`n" -ForegroundColor DarkGray

if ($LASTEXITCODE -ne 0) {
    Write-Host "  [WARN] Deployment script returned non-zero exit code" -ForegroundColor Yellow
    Write-Host "  Check output above for errors. Continuing health check...`n" -ForegroundColor Gray
}

# Health check
Write-Host "[STEP 4/5] Verifying Blockscout is responding..." -ForegroundColor Yellow
Start-Sleep -Seconds 5

try {
    $healthCheck = Invoke-WebRequest -Uri "http://${ValidatorIP}:4000" -TimeoutSec 10 -ErrorAction Stop
    Write-Host "  [OK] Blockscout responding on port 4000" -ForegroundColor Green
    Write-Host "  Status: $($healthCheck.StatusCode)`n" -ForegroundColor Gray
} catch {
    Write-Host "  [WARN] Blockscout not responding yet" -ForegroundColor Yellow
    Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor DarkGray
    Write-Host "  This may be normal during initial startup. Give it 2-3 minutes.`n" -ForegroundColor Gray
}

# Cloudflare DNS setup
Write-Host "[STEP 5/5] Configuring Cloudflare tunnel route..." -ForegroundColor Yellow
Write-Host "  Checking if scan.unykorn.org route exists...`n" -ForegroundColor Gray

# Add cloudflared to PATH
$env:PATH += ";$env:USERPROFILE"

# Try to add route
$routeCmd = "cloudflared tunnel route dns $TunnelName scan.unykorn.org"
$routeResult = cmd /c $routeCmd 2>&1

if ($routeResult -match "Added CNAME") {
    Write-Host "  [OK] DNS route added successfully" -ForegroundColor Green
} elseif ($routeResult -match "already exists") {
    Write-Host "  [INFO] DNS route already exists" -ForegroundColor Cyan
    Write-Host "  If scan.unykorn.org doesn't work, delete the existing DNS record" -ForegroundColor Yellow
    Write-Host "  in Cloudflare Dashboard and re-run this script.`n" -ForegroundColor Yellow
} else {
    Write-Host "  [WARN] Route command output:" -ForegroundColor Yellow
    Write-Host "  $routeResult`n" -ForegroundColor DarkGray
}

# Summary
Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "   DEPLOYMENT COMPLETE" -ForegroundColor Cyan
Write-Host "============================================================`n" -ForegroundColor Cyan

Write-Host "Blockscout Status:" -ForegroundColor White
Write-Host "  Local URL:  http://${ValidatorIP}:4000" -ForegroundColor Gray
Write-Host "  Public URL: https://scan.unykorn.org (via Cloudflare)`n" -ForegroundColor Gray

Write-Host "Next Steps:" -ForegroundColor White
Write-Host "  1. Restart Cloudflare tunnel:" -ForegroundColor Gray
Write-Host "     .\START_CLOUDFLARE_TUNNEL.ps1`n" -ForegroundColor Cyan

Write-Host "  2. Visit https://scan.unykorn.org" -ForegroundColor Gray
Write-Host "     (First load may be slow as Blockscout indexes blocks)`n" -ForegroundColor DarkGray

Write-Host "  3. Verify explorer shows:" -ForegroundColor Gray
Write-Host "     - Chain ID: 1337" -ForegroundColor DarkGray
Write-Host "     - Latest block: ~16000+" -ForegroundColor DarkGray
Write-Host "     - Validator addresses" -ForegroundColor DarkGray
Write-Host "     - Real-time block production`n" -ForegroundColor DarkGray

Write-Host "Troubleshooting:" -ForegroundColor White
Write-Host "  If explorer doesn't load:" -ForegroundColor Gray
Write-Host "  1. SSH to validator: ssh -i `"$SSHKeyPath`" ubuntu@$ValidatorIP" -ForegroundColor DarkGray
Write-Host "  2. Check logs: sudo docker logs blockscout" -ForegroundColor DarkGray
Write-Host "  3. Check DB: sudo docker logs postgres" -ForegroundColor DarkGray
Write-Host "  4. Restart: sudo docker restart blockscout`n" -ForegroundColor DarkGray

Write-Host "Explorer deployed! 🎉`n" -ForegroundColor Green
