# DEPLOY_FULL_VALIDATOR_NETWORK.ps1
# ============================================
# Deploy 3 Additional Validators to AWS
# Creates a 4-validator BFT-tolerant network
# ============================================

param(
    [string]$AWSRegion = "us-east-1",
    [string]$InstanceType = "t3.medium",
    [string]$KeyPairName = "unykorn-validators"
)

$ErrorActionPreference = "Stop"

Write-Host "╔══════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║      UNYKORN MAINNET - FULL VALIDATOR NETWORK DEPLOYMENT        ║" -ForegroundColor Cyan
Write-Host "║                   Deploying Validators 2-4                       ║" -ForegroundColor Cyan
Write-Host "╚══════════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan

# Check AWS CLI
if (-not (Get-Command aws -ErrorAction SilentlyContinue)) {
    Write-Host "[ERROR] AWS CLI not found. Install from: https://aws.amazon.com/cli/" -ForegroundColor Red
    exit 1
}

Write-Host "`n[STEP 1/10] Verifying AWS credentials..." -ForegroundColor Yellow
try {
    aws sts get-caller-identity | Out-Null
    Write-Host "[OK] AWS credentials valid" -ForegroundColor Green
} catch {
    Write-Host "[ERROR] AWS credentials not configured. Run: aws configure" -ForegroundColor Red
    exit 1
}

# Fetch current mainnet status
Write-Host "`n[STEP 2/10] Checking mainnet status..." -ForegroundColor Yellow
$rpcUrl = "http://3.226.97.70:8545"
$blockResponse = Invoke-WebRequest -Uri $rpcUrl -Method POST `
    -Headers @{"Content-Type"="application/json"} `
    -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' `
    -UseBasicParsing

$currentBlock = [Convert]::ToInt32((($blockResponse.Content | ConvertFrom-Json).result), 16)
Write-Host "[OK] Validator #1 at block: $currentBlock" -ForegroundColor Green

# Create AMI launch template
Write-Host "`n[STEP 3/10] Creating validator launch template..." -ForegroundColor Yellow

$userData = @"
#!/bin/bash
# Validator auto-configuration
apt-get update
apt-get install -y docker.io docker-compose jq curl

# Enable Docker
systemctl enable docker
systemctl start docker

# Create validator directory
mkdir -p /opt/unykorn/validator/config
cd /opt/unykorn/validator

# Deployment script will be uploaded separately
"@

$userDataBase64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($userData))

# Get latest Ubuntu AMI
Write-Host "[INFO] Finding latest Ubuntu 22.04 AMI..." -ForegroundColor Cyan
$amiId = aws ec2 describe-images `
    --region $AWSRegion `
    --owners 099720109477 `
    --filters "Name=name,Values=ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*" `
    --query 'sort_by(Images, &CreationDate)[-1].ImageId' `
    --output text

Write-Host "[OK] Using AMI: $amiId" -ForegroundColor Green

# Security group for validators
Write-Host "`n[STEP 4/10] Creating security group..." -ForegroundColor Yellow

$sgName = "unykorn-validators-sg"
$sgExists = aws ec2 describe-security-groups --region $AWSRegion --group-names $sgName 2>$null

if (-not $sgExists) {
    $vpcId = aws ec2 describe-vpcs --region $AWSRegion --filters "Name=isDefault,Values=true" --query "Vpcs[0].VpcId" --output text
    
    $sgId = aws ec2 create-security-group `
        --region $AWSRegion `
        --group-name $sgName `
        --description "Unykorn Validator Security Group" `
        --vpc-id $vpcId `
        --query 'GroupId' --output text

    # Allow SSH
    aws ec2 authorize-security-group-ingress --region $AWSRegion --group-id $sgId --protocol tcp --port 22 --cidr 0.0.0.0/0 | Out-Null
    
    # Allow RPC (8545-8548)
    aws ec2 authorize-security-group-ingress --region $AWSRegion --group-id $sgId --protocol tcp --port 8545-8548 --cidr 0.0.0.0/0 | Out-Null
    
    # Allow P2P (30303-30306)
    aws ec2 authorize-security-group-ingress --region $AWSRegion --group-id $sgId --protocol tcp --port 30303-30306 --cidr 0.0.0.0/0 | Out-Null
    aws ec2 authorize-security-group-ingress --region $AWSRegion --group-id $sgId --protocol udp --port 30303-30306 --cidr 0.0.0.0/0 | Out-Null
    
    # Allow metrics (9545-9548)
    aws ec2 authorize-security-group-ingress --region $AWSRegion --group-id $sgId --protocol tcp --port 9545-9548 --cidr 0.0.0.0/0 | Out-Null

    Write-Host "[OK] Security group created: $sgId" -ForegroundColor Green
} else {
    $sgId = aws ec2 describe-security-groups --region $AWSRegion --group-names $sgName --query "SecurityGroups[0].GroupId" --output text
    Write-Host "[OK] Using existing security group: $sgId" -ForegroundColor Green
}

# Launch 3 EC2 instances
Write-Host "`n[STEP 5/10] Launching 3 EC2 instances for validators 2-4..." -ForegroundColor Yellow

$instanceIds = @()
for ($i = 2; $i -le 4; $i++) {
    Write-Host "[INFO] Launching validator #$i..." -ForegroundColor Cyan
    
    $instanceId = aws ec2 run-instances `
        --region $AWSRegion `
        --image-id $amiId `
        --instance-type $InstanceType `
        --key-name $KeyPairName `
        --security-group-ids $sgId `
        --user-data $userDataBase64 `
        --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=unykorn-validator-$i},{Key=Project,Value=Unykorn},{Key=Role,Value=Validator}]" `
        --query 'Instances[0].InstanceId' `
        --output text

    $instanceIds += $instanceId
    Write-Host "[OK] Validator #$i launched: $instanceId" -ForegroundColor Green
}

# Wait for instances to be running
Write-Host "`n[STEP 6/10] Waiting for instances to start..." -ForegroundColor Yellow
aws ec2 wait instance-running --region $AWSRegion --instance-ids $instanceIds
Write-Host "[OK] All instances running" -ForegroundColor Green

# Get public IPs
Write-Host "`n[STEP 7/10] Retrieving instance IPs..." -ForegroundColor Yellow
$validatorIPs = @{}
for ($i = 0; $i -lt $instanceIds.Count; $i++) {
    $validatorNum = $i + 2
    $ip = aws ec2 describe-instances `
        --region $AWSRegion `
        --instance-ids $instanceIds[$i] `
        --query 'Reservations[0].Instances[0].PublicIpAddress' `
        --output text
    
    $validatorIPs["validator$validatorNum"] = $ip
    Write-Host "[OK] Validator #${validatorNum}: $ip" -ForegroundColor Green
}

# Wait for SSH to be ready
Write-Host "`n[STEP 8/10] Waiting for SSH access..." -ForegroundColor Yellow
Start-Sleep -Seconds 60
Write-Host "[OK] SSH should be ready" -ForegroundColor Green

# Generate deployment instructions
Write-Host "`n[STEP 9/10] Generating deployment scripts..." -ForegroundColor Yellow

$deployInstructions = @"
# VALIDATOR DEPLOYMENT INSTRUCTIONS
# ===================================

Your 3 new EC2 instances are ready:

Validator #2: $($validatorIPs['validator2'])
Validator #3: $($validatorIPs['validator3'])
Validator #4: $($validatorIPs['validator4'])

Instance IDs:
- Validator #2: $($instanceIds[0])
- Validator #3: $($instanceIds[1])
- Validator #4: $($instanceIds[2])

## NEXT STEPS

### 1. Upload deployment script to each instance:

``````powershell
scp -i "C:\path\to\$KeyPairName.pem" DEPLOY_VALIDATOR_2_AWS.sh ubuntu@$($validatorIPs['validator2']):/tmp/
scp -i "C:\path\to\$KeyPairName.pem" DEPLOY_VALIDATOR_2_AWS.sh ubuntu@$($validatorIPs['validator3']):/tmp/
scp -i "C:\path\to\$KeyPairName.pem" DEPLOY_VALIDATOR_2_AWS.sh ubuntu@$($validatorIPs['validator4']):/tmp/
``````

### 2. SSH to each instance and run:

``````bash
# Validator #2
ssh -i "C:\path\to\$KeyPairName.pem" ubuntu@$($validatorIPs['validator2'])
sudo bash /tmp/DEPLOY_VALIDATOR_2_AWS.sh

# Validator #3
ssh -i "C:\path\to\$KeyPairName.pem" ubuntu@$($validatorIPs['validator3'])
sudo bash /tmp/DEPLOY_VALIDATOR_2_AWS.sh

# Validator #4
ssh -i "C:\path\to\$KeyPairName.pem" ubuntu@$($validatorIPs['validator4'])
sudo bash /tmp/DEPLOY_VALIDATOR_2_AWS.sh
``````

### 3. Add validators to mainnet via QBFT API:

``````bash
# On Validator #1 (3.226.97.70), propose new validators:
curl -X POST -H "Content-Type: application/json" \
  --data '{"jsonrpc":"2.0","method":"qbft_proposeValidatorVote","params":["VALIDATOR_2_ADDRESS",true],"id":1}' \
  http://localhost:8545

curl -X POST -H "Content-Type: application/json" \
  --data '{"jsonrpc":"2.0","method":"qbft_proposeValidatorVote","params":["VALIDATOR_3_ADDRESS",true],"id":1}' \
  http://localhost:8545

curl -X POST -H "Content-Type: application/json" \
  --data '{"jsonrpc":"2.0","method":"qbft_proposeValidatorVote","params":["VALIDATOR_4_ADDRESS",true],"id":1}' \
  http://localhost:8545
``````

### 4. Update static-nodes.json on all validators

### 5. Verify 4-validator consensus:

``````bash
# Check peer count (should be 3 on each validator)
curl -X POST -H "Content-Type: application/json" \
  --data '{"jsonrpc":"2.0","method":"net_peerCount","params":[],"id":1}' \
  http://$($validatorIPs['validator2']):8547
``````

## AWS MANAGEMENT

View instances in AWS Console:
https://console.aws.amazon.com/ec2/v2/home?region=$AWSRegion#Instances

Stop all validators:
``````powershell
aws ec2 stop-instances --region $AWSRegion --instance-ids $($instanceIds -join ' ')
``````

Terminate all validators (CAUTION):
``````powershell
aws ec2 terminate-instances --region $AWSRegion --instance-ids $($instanceIds -join ' ')
``````
"@

$deployInstructions | Out-File "VALIDATOR_DEPLOYMENT_GUIDE.txt" -Encoding UTF8

Write-Host "`n[STEP 10/10] Saving configuration..." -ForegroundColor Yellow

$config = @{
    timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    region = $AWSRegion
    instanceType = $InstanceType
    securityGroup = $sgId
    validators = @{
        validator2 = @{
            instanceId = $instanceIds[0]
            publicIP = $validatorIPs['validator2']
            rpcPort = 8547
            p2pPort = 30304
        }
        validator3 = @{
            instanceId = $instanceIds[1]
            publicIP = $validatorIPs['validator3']
            rpcPort = 8548
            p2pPort = 30305
        }
        validator4 = @{
            instanceId = $instanceIds[2]
            publicIP = $validatorIPs['validator4']
            rpcPort = 8549
            p2pPort = 30306
        }
    }
}

$config | ConvertTo-Json -Depth 5 | Out-File "validator-network-config.json" -Encoding UTF8

Write-Host "`n" + ("="*70) -ForegroundColor Cyan
Write-Host "DEPLOYMENT SUMMARY" -ForegroundColor Cyan
Write-Host ("="*70) -ForegroundColor Cyan
Write-Host "[OK] 3 EC2 instances launched successfully" -ForegroundColor Green
Write-Host "[OK] Security group configured: $sgId" -ForegroundColor Green
Write-Host "[OK] Validator IPs assigned" -ForegroundColor Green
Write-Host "[OK] Instructions saved to: VALIDATOR_DEPLOYMENT_GUIDE.txt" -ForegroundColor Green
Write-Host "[OK] Config saved to: validator-network-config.json" -ForegroundColor Green
Write-Host "`nValidator #2: $($validatorIPs['validator2'])" -ForegroundColor Yellow
Write-Host "Validator #3: $($validatorIPs['validator3'])" -ForegroundColor Yellow
Write-Host "Validator #4: $($validatorIPs['validator4'])" -ForegroundColor Yellow
Write-Host "`nNext: Follow steps in VALIDATOR_DEPLOYMENT_GUIDE.txt" -ForegroundColor Cyan
Write-Host ("="*70) -ForegroundColor Cyan
