#Requires -Version 5.1
<#
.SYNOPSIS
    Simple validator deployment - uploads bash script and executes
#>

$ErrorActionPreference = "Stop"

Write-Host "`n=== Unykorn L1 Validator Deployment ===" -ForegroundColor Cyan
Write-Host ""

$sshKey = "C:\Users\Kevan\donk x\donkx-prod.pem"
$validatorIP = "44.198.125.22"
$mainIP = "3.226.97.70"

# Step 1: Check if instance is reachable
Write-Host "Step 1: Testing connectivity..." -ForegroundColor Yellow
try {
    $null = ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 -i $sshKey "ubuntu@$validatorIP" "echo 'Connected'" 2>&1
    Write-Host "OK - Instance is reachable" -ForegroundColor Green
} catch {
    Write-Host "FAILED - Instance not reachable. Please:" -ForegroundColor Red
    Write-Host "  1. Start instance i-0a85c20a1e3eedc37 in AWS Console" -ForegroundColor Yellow
    Write-Host "  2. Wait 2-3 minutes for boot" -ForegroundColor Yellow
    Write-Host "  3. Run this script again" -ForegroundColor Yellow
    exit 1
}

# Step 2: Copy genesis from main validator
Write-Host "`nStep 2: Copying genesis from main validator..." -ForegroundColor Yellow
ssh -o StrictHostKeyChecking=no -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" "ubuntu@$mainIP" "sudo cp /home/ubuntu/genesis-final.json /tmp/ && sudo chmod 644 /tmp/genesis-final.json"
Write-Host "OK" -ForegroundColor Green

# Step 3: Upload deployment script
Write-Host "`nStep 3: Uploading deployment script..." -ForegroundColor Yellow
scp -o StrictHostKeyChecking=no -i $sshKey "deploy_validators.sh" "ubuntu@${validatorIP}:/tmp/"
Write-Host "OK" -ForegroundColor Green

# Step 4: Execute deployment
Write-Host "`nStep 4: Executing deployment (this takes 2-3 minutes)..." -ForegroundColor Yellow
Write-Host ""
ssh -o StrictHostKeyChecking=no -i $sshKey "ubuntu@$validatorIP" "sudo bash /tmp/deploy_validators.sh"

# Step 5: Summary
Write-Host ""
Write-Host "=== Deployment Complete ===" -ForegroundColor Green
Write-Host ""
Write-Host "Check status with:" -ForegroundColor Yellow
Write-Host "  ssh -i `"$sshKey`" ubuntu@$validatorIP 'cd ~/unykorn-validators && docker compose ps'" -ForegroundColor Gray
Write-Host ""
Write-Host "View logs with:" -ForegroundColor Yellow
Write-Host "  ssh -i `"$sshKey`" ubuntu@$validatorIP 'docker logs unykorn-validator-5 -f'" -ForegroundColor Gray
Write-Host ""
