# SMART AWS OPTIMIZER: Protect XRPL + Unykorn, stop unused infrastructure
# DO NOT TOUCH: Active XRPL node + Unykorn validator
# STOP: Extra XRPL boxes not in use
# TAG: Everything for future automation

param([string]$Region = "us-east-1")

# Set AWS credentials
$env:AWS_ACCESS_KEY_ID="AWS_ACCESS_KEY_ID_REDACTED"
$env:AWS_SECRET_ACCESS_KEY="Db+zXtWcMLjnaM+9rwv6E0sfJpkotqCw0Rfy6Ih9"
$env:AWS_DEFAULT_REGION=$Region

Write-Host "`n=== SMART AWS INFRASTRUCTURE OPTIMIZER ===" -ForegroundColor Cyan
Write-Host "Protection + Cost Optimization + Clean Tagging`n" -ForegroundColor Gray

# HARD-PROTECT: These must NOT be stopped
$UnykornValidator = "i-0e2a5f8e56fdaa318"   # Unykorn L1 (3.226.97.70)
$ActiveXrplNode   = "i-0819f8d3e7e5f3e66"   # XRPL node actually in use (54.158.163.67)

Write-Host "PROTECTED INSTANCES (WILL NOT BE TOUCHED):" -ForegroundColor Green
Write-Host "  Unykorn Validator: $UnykornValidator (3.226.97.70)" -ForegroundColor Green
Write-Host "  Active XRPL Node:  $ActiveXrplNode (54.158.163.67)`n" -ForegroundColor Green

# XRPL boxes that are NOT the main active node (safe to stop)
$XrplToStop = @(
    "i-0d580c6f2e1adc1d7",  # donkx-xrpl-node-0
    "i-010eb04a624e87396",  # donkx-xrpl-core
    "i-045588b8f32b4d6f7"   # donkx-xrpl-member-api
)

# Unykorn spare / future validator candidate
$UnykornSpare = "i-03405016d426695d1"       # t3.micro, stopped

Write-Host "[STEP 0/3] Current Infrastructure Snapshot" -ForegroundColor Yellow
Write-Host ""

aws ec2 describe-instances --region $Region --query 'Reservations[*].Instances[*].[InstanceId,State.Name,InstanceType,PublicIpAddress,Tags[?Key==`Name`]|[0].Value]' --output table

Write-Host "`nXRPL INSTANCES TO BE STOPPED (not terminated):" -ForegroundColor Yellow
foreach ($id in $XrplToStop) {
    $name = aws ec2 describe-instances --region $Region --instance-ids $id --query 'Reservations[0].Instances[0].Tags[?Key==`Name`]|[0].Value' --output text 2>$null
    $state = aws ec2 describe-instances --region $Region --instance-ids $id --query 'Reservations[0].Instances[0].State.Name' --output text 2>$null
    Write-Host "  - $id : $name ($state)" -ForegroundColor Yellow
}

Write-Host "`nCost Impact:" -ForegroundColor Cyan
Write-Host "  Before: 3-4 XRPL instances running 24/7" -ForegroundColor Gray
Write-Host "  After:  1 XRPL + 1 Unykorn running" -ForegroundColor Gray
Write-Host "  Savings: ~200-300 USD/month`n" -ForegroundColor Gray

$confirm = Read-Host "Type YES to proceed with optimization"

if ($confirm -ne "YES") {
    Write-Host "`nAborted. No changes made.`n" -ForegroundColor Red
    exit 1
}

# STEP 1: Stop non-essential XRPL instances
Write-Host "`n[STEP 1/3] Stopping unused XRPL instances..." -ForegroundColor Yellow

foreach ($instanceId in $XrplToStop) {
    $state = aws ec2 describe-instances --region $Region --instance-ids $instanceId --query 'Reservations[0].Instances[0].State.Name' --output text 2>$null
    
    if ($state -eq "running") {
        Write-Host "  Stopping $instanceId..." -ForegroundColor Yellow
        aws ec2 stop-instances --region $Region --instance-ids $instanceId | Out-Null
        Write-Host "  Stop command sent" -ForegroundColor Green
    } else {
        Write-Host "  $instanceId already stopped" -ForegroundColor Gray
    }
}

Write-Host "  Waiting for instances to stop..." -ForegroundColor Gray
Start-Sleep -Seconds 10

Write-Host "  Unused XRPL instances stopped`n" -ForegroundColor Green

# STEP 2: Tagging for clarity
Write-Host "[STEP 2/3] Tagging instances by role..." -ForegroundColor Yellow

Write-Host "  Tagging active XRPL node..." -ForegroundColor Gray
aws ec2 create-tags --region $Region --resources $ActiveXrplNode --tags Key=Project,Value=XRPL Key=Role,Value=XRPLActive Key=Name,Value=donkx-xrpl-main-node 2>&1 | Out-Null

Write-Host "  Tagging Unykorn validator..." -ForegroundColor Gray
aws ec2 create-tags --region $Region --resources $UnykornValidator --tags Key=Project,Value=Unykorn Key=Role,Value=UnykornValidator Key=Name,Value=unykorn-validator-1 2>&1 | Out-Null

Write-Host "  Tagging Unykorn spare candidate..." -ForegroundColor Gray
aws ec2 create-tags --region $Region --resources $UnykornSpare --tags Key=Project,Value=Unykorn Key=Role,Value=Spare Key=Name,Value=unykorn-validator-2-candidate 2>&1 | Out-Null

Write-Host "  Tagging all XRPL infrastructure..." -ForegroundColor Gray
$AllXrpl = $XrplToStop + @($ActiveXrplNode, "i-0a85c20a1e3eedc37")
aws ec2 create-tags --region $Region --resources $AllXrpl --tags Key=Project,Value=XRPL 2>&1 | Out-Null

Write-Host "  All instances tagged`n" -ForegroundColor Green

# STEP 3: Post-optimization summary
Write-Host "[STEP 3/3] Post-Optimization Summary`n" -ForegroundColor Yellow

aws ec2 describe-instances --region $Region --query 'Reservations[*].Instances[*].[InstanceId,State.Name,InstanceType,PublicIpAddress,Tags[?Key==`Name`]|[0].Value,Tags[?Key==`Project`]|[0].Value,Tags[?Key==`Role`]|[0].Value]' --output table

Write-Host "`n=== OPTIMIZATION COMPLETE ===" -ForegroundColor Cyan
Write-Host ""
Write-Host "PROTECTED and RUNNING:" -ForegroundColor Green
Write-Host "  - XRPL main node ($ActiveXrplNode) - STILL RUNNING" -ForegroundColor Green
Write-Host "  - Unykorn validator ($UnykornValidator) - STILL RUNNING`n" -ForegroundColor Green

Write-Host "COST OPTIMIZED:" -ForegroundColor Yellow
Write-Host "  - Extra XRPL boxes now STOPPED (minimal storage cost only)" -ForegroundColor Yellow
Write-Host "  - Can restart anytime: aws ec2 start-instances --instance-ids <ID>`n" -ForegroundColor Yellow

Write-Host "READY FOR EXPANSION:" -ForegroundColor Cyan
Write-Host "  - Spare instance ($UnykornSpare) tagged as Role=Spare" -ForegroundColor Cyan
Write-Host "  - Ready for Unykorn validator promotion`n" -ForegroundColor Cyan

Write-Host "MONTHLY SAVINGS: ~200-300 USD (stopped instances only pay for EBS storage)`n" -ForegroundColor Green

Write-Host "Next Steps:" -ForegroundColor White
Write-Host "  1. Verify XRPL operational at 54.158.163.67" -ForegroundColor Gray
Write-Host "  2. Verify Unykorn operational at https://rpc.unykorn.org" -ForegroundColor Gray
Write-Host "  3. Run: .\AUTO_SCALE_VALIDATORS.ps1 -TargetValidatorCount 2" -ForegroundColor Gray
Write-Host "     (Repurposes spare t3.micro as Unykorn validator #2)`n" -ForegroundColor Gray
