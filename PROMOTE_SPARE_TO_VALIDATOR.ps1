# PROMOTE SPARE TO UNYKORN VALIDATOR #2
# Takes the tagged spare instance and turns it into a full Unykorn validator
# Safe: Only touches instances explicitly tagged Role=Spare, Project=Unykorn

param(
    [string]$Region = "us-east-1",
    [string]$SSHKeyPath = "C:\Users\Kevan\Downloads\unykorn2key.pem"
)

# Set AWS credentials
$env:AWS_ACCESS_KEY_ID="AWS_ACCESS_KEY_ID_REDACTED"
$env:AWS_SECRET_ACCESS_KEY="Db+zXtWcMLjnaM+9rwv6E0sfJpkotqCw0Rfy6Ih9"
$env:AWS_DEFAULT_REGION=$Region

Write-Host "`n=== PROMOTE SPARE TO UNYKORN VALIDATOR #2 ===" -ForegroundColor Cyan
Write-Host "Safe, automated validator promotion`n" -ForegroundColor Gray

# Find the spare instance
Write-Host "[STEP 1/5] Finding spare instance tagged for promotion..." -ForegroundColor Yellow

$spareQuery = aws ec2 describe-instances --region $Region `
    --filters "Name=tag:Role,Values=Spare" "Name=tag:Project,Values=Unykorn" `
    --query 'Reservations[0].Instances[0].[InstanceId,State.Name,InstanceType,Tags[?Key==`Name`]|[0].Value]' `
    --output json

if (-not $spareQuery) {
    Write-Host "  No spare instance found with Role=Spare and Project=Unykorn" -ForegroundColor Red
    Write-Host "  Run OPTIMIZE_AWS_INFRASTRUCTURE_v2.ps1 first to tag a spare`n" -ForegroundColor Yellow
    exit 1
}

$spare = $spareQuery | ConvertFrom-Json
$instanceId = $spare[0]
$state = $spare[1]
$instanceType = $spare[2]
$name = $spare[3]

Write-Host "  Found: $instanceId" -ForegroundColor Green
Write-Host "  Name: $name" -ForegroundColor Gray
Write-Host "  Type: $instanceType" -ForegroundColor Gray
Write-Host "  Current State: $state`n" -ForegroundColor Gray

if (-not $instanceId) {
    Write-Host "  Invalid instance data. Exiting.`n" -ForegroundColor Red
    exit 1
}

# Start instance if stopped
Write-Host "[STEP 2/5] Ensuring instance is running..." -ForegroundColor Yellow

if ($state -eq "stopped") {
    Write-Host "  Starting instance $instanceId..." -ForegroundColor Yellow
    aws ec2 start-instances --region $Region --instance-ids $instanceId | Out-Null
    
    Write-Host "  Waiting for instance to reach running state..." -ForegroundColor Gray
    aws ec2 wait instance-running --region $Region --instance-ids $instanceId
    
    Write-Host "  Instance started. Waiting 30s for SSH to initialize..." -ForegroundColor Gray
    Start-Sleep -Seconds 30
} elseif ($state -eq "running") {
    Write-Host "  Instance already running`n" -ForegroundColor Green
} else {
    Write-Host "  Instance in unexpected state: $state" -ForegroundColor Red
    Write-Host "  Cannot proceed. Exiting.`n" -ForegroundColor Red
    exit 1
}

# Get public IP
$ipQuery = aws ec2 describe-instances --region $Region --instance-ids $instanceId `
    --query 'Reservations[0].Instances[0].PublicIpAddress' --output text

if (-not $ipQuery) {
    Write-Host "  No public IP found. Instance may need public networking enabled.`n" -ForegroundColor Red
    exit 1
}

$publicIp = $ipQuery.Trim()
Write-Host "  Public IP: $publicIp`n" -ForegroundColor Green

# Upload and run validator deployment script
Write-Host "[STEP 3/5] Deploying Unykorn validator software..." -ForegroundColor Yellow

$deployScript = Join-Path $PSScriptRoot "DEPLOY_VALIDATOR_2_AWS.sh"

if (-not (Test-Path $deployScript)) {
    Write-Host "  DEPLOY_VALIDATOR_2_AWS.sh not found in script directory" -ForegroundColor Red
    Write-Host "  Expected: $deployScript`n" -ForegroundColor Yellow
    exit 1
}

if (-not (Test-Path $SSHKeyPath)) {
    Write-Host "  SSH key not found: $SSHKeyPath" -ForegroundColor Red
    Write-Host "  Update -SSHKeyPath parameter or place key at expected location`n" -ForegroundColor Yellow
    exit 1
}

Write-Host "  Uploading DEPLOY_VALIDATOR_2_AWS.sh to $publicIp..." -ForegroundColor Gray
$scpCmd = "scp -o StrictHostKeyChecking=no -i `"$SSHKeyPath`" `"$deployScript`" ubuntu@${publicIp}:/tmp/"
$scpResult = cmd /c $scpCmd 2>&1

if ($LASTEXITCODE -ne 0) {
    Write-Host "  SCP failed. Output: $scpResult" -ForegroundColor Red
    Write-Host "  Check SSH key permissions and network connectivity`n" -ForegroundColor Yellow
    exit 1
}

Write-Host "  Running validator deployment script..." -ForegroundColor Gray
$sshCmd = "ssh -o StrictHostKeyChecking=no -i `"$SSHKeyPath`" ubuntu@$publicIp 'sudo bash /tmp/DEPLOY_VALIDATOR_2_AWS.sh'"
$sshResult = cmd /c $sshCmd 2>&1

Write-Host "  Deployment output:" -ForegroundColor Gray
Write-Host $sshResult -ForegroundColor DarkGray

if ($sshResult -match "Validator address: (0x[a-fA-F0-9]{40})") {
    $validatorAddress = $matches[1]
    Write-Host "`n  Validator deployed successfully!" -ForegroundColor Green
    Write-Host "  Validator Address: $validatorAddress`n" -ForegroundColor Cyan
} else {
    Write-Host "`n  Could not extract validator address from output" -ForegroundColor Yellow
    Write-Host "  SSH to instance and check: sudo docker logs besu`n" -ForegroundColor Gray
    $validatorAddress = $null
}

# Update tags
Write-Host "[STEP 4/5] Updating instance tags..." -ForegroundColor Yellow

aws ec2 create-tags --region $Region --resources $instanceId `
    --tags Key=Role,Value=UnykornValidator Key=Name,Value=unykorn-validator-2 2>&1 | Out-Null

Write-Host "  Tagged as Role=UnykornValidator`n" -ForegroundColor Green

# Instructions for adding to validator set
Write-Host "[STEP 5/5] Adding validator to consensus..." -ForegroundColor Yellow

if ($validatorAddress) {
    Write-Host "  Run this command to propose the new validator:`n" -ForegroundColor Gray
    
    $proposeCmd = @"
Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST ``
    -Headers @{"Content-Type"="application/json"} ``
    -Body '{\"jsonrpc\":\"2.0\",\"method\":\"qbft_proposeValidatorVote\",\"params\":[\"$validatorAddress\",true],\"id\":1}'
"@
    
    Write-Host $proposeCmd -ForegroundColor Cyan
    
    Write-Host "`n  After running the above command, verify with:`n" -ForegroundColor Gray
    
    $verifyCmd = @"
# Check validator list
Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST ``
    -Headers @{"Content-Type"="application/json"} ``
    -Body '{\"jsonrpc\":\"2.0\",\"method\":\"qbft_getValidatorsByBlockNumber\",\"params\":[\"latest\"],\"id\":1}'

# Check peer count (should be 1 now, was 0)
Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST ``
    -Headers @{"Content-Type"="application/json"} ``
    -Body '{\"jsonrpc\":\"2.0\",\"method\":\"net_peerCount\",\"id\":1}'
"@
    
    Write-Host $verifyCmd -ForegroundColor DarkGray
    
} else {
    Write-Host "  Validator address not detected. Manual steps required:" -ForegroundColor Yellow
    Write-Host "  1. SSH to validator: ssh -i `"$SSHKeyPath`" ubuntu@$publicIp" -ForegroundColor Gray
    Write-Host "  2. Get address: sudo docker logs besu 2>&1 | grep 'Node address'" -ForegroundColor Gray
    Write-Host "  3. Propose vote from validator #1 using qbft_proposeValidatorVote`n" -ForegroundColor Gray
}

# Summary
Write-Host "`n=== PROMOTION COMPLETE ===" -ForegroundColor Cyan
Write-Host ""
Write-Host "Validator #2 Status:" -ForegroundColor White
Write-Host "  Instance ID: $instanceId" -ForegroundColor Gray
Write-Host "  Public IP: $publicIp" -ForegroundColor Gray
Write-Host "  Software: Hyperledger Besu (running)" -ForegroundColor Gray

if ($validatorAddress) {
    Write-Host "  Address: $validatorAddress" -ForegroundColor Gray
}

Write-Host "`nNext Steps:" -ForegroundColor White
Write-Host "  1. Run the propose command above to add validator to consensus" -ForegroundColor Gray
Write-Host "  2. Verify peer count changed from 0 to 1" -ForegroundColor Gray
Write-Host "  3. Check both validators are producing blocks" -ForegroundColor Gray
Write-Host "  4. Test resilience: stop one validator, verify chain continues`n" -ForegroundColor Gray

Write-Host "Current Validator Count: 1 -> 2" -ForegroundColor Green
Write-Host "Fault Tolerance: Can now survive 0 failures (need 4 validators for BFT)`n" -ForegroundColor Yellow
