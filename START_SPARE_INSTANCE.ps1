#Requires -Version 5.1
<#
.SYNOPSIS
    Quick start and verify i-0a85c20a1e3eedc37
#>

Write-Host "`n🚀 Starting Unykorn L1 Instance (i-0a85c20a1e3eedc37)..." -ForegroundColor Cyan

# Start instance
Write-Host "`n1️⃣  Sending start command..." -ForegroundColor Yellow
aws ec2 start-instances --instance-ids i-0a85c20a1e3eedc37 --region us-east-1 | ConvertFrom-Json | Select-Object -ExpandProperty StartingInstances | Format-Table -AutoSize

Write-Host "`n2️⃣  Waiting for instance to initialize (45 seconds)..." -ForegroundColor Yellow
Start-Sleep -Seconds 45

# Check status
Write-Host "`n3️⃣  Checking instance status..." -ForegroundColor Yellow
aws ec2 describe-instances --instance-ids i-0a85c20a1e3eedc37 --region us-east-1 --query 'Reservations[0].Instances[0].[InstanceId,State.Name,PublicIpAddress,InstanceType]' --output table

# Test connectivity
Write-Host "`n4️⃣  Testing SSH connectivity to 44.198.125.22..." -ForegroundColor Yellow
$testResult = ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 -i "C:\Users\Kevan\donk x\donkx-prod.pem" ubuntu@44.198.125.22 "uptime" 2>&1

if ($LASTEXITCODE -eq 0) {
    Write-Host "✅ SSH Connection Successful!" -ForegroundColor Green
    Write-Host $testResult
    Write-Host "`n🎯 Instance is ready for validator deployment!" -ForegroundColor Green
    Write-Host "`nRun this command to deploy validators:" -ForegroundColor Yellow
    Write-Host ".\DEPLOY_ADDITIONAL_VALIDATORS.ps1" -ForegroundColor Cyan
} else {
    Write-Host "⚠️  SSH not ready yet, try again in 30 seconds" -ForegroundColor Yellow
}
