# AUTO_SCALE_VALIDATORS.ps1
# Intelligent validator deployment: reuse spares → create new if needed
# SAFE: Only touches instances explicitly tagged for reuse

param(
    [int]$TargetValidatorCount = 4,
    [string]$Region = "us-east-1",
    [string]$KeyPairName = "donkx-fastrun",
    [string]$SSHKeyPath = "C:\Users\Kevan\donk x\donkx-master",
    [string]$RemoteBootstrapScript = "/tmp/DEPLOY_VALIDATOR_2_AWS.sh",
    [switch]$DryRun
)

$ErrorActionPreference = "Continue"

Write-Host "`n╔══════════════════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║               UNYKORN VALIDATOR AUTO-SCALER                                  ║" -ForegroundColor Cyan
Write-Host "╚══════════════════════════════════════════════════════════════════════════════╝`n" -ForegroundColor Cyan

Write-Host "Configuration:" -ForegroundColor Yellow
Write-Host "  Target Validators: $TargetValidatorCount" -ForegroundColor White
Write-Host "  Region: $Region" -ForegroundColor White
Write-Host "  Key Pair: $KeyPairName" -ForegroundColor White
Write-Host "  Dry Run: $DryRun`n" -ForegroundColor White

# ============================================================================
# STEP 1: COUNT EXISTING VALIDATORS
# ============================================================================

Write-Host "[STEP 1/5] Counting existing validators..." -ForegroundColor Yellow

try {
    $validatorQuery = aws ec2 describe-instances `
        --region $Region `
        --filters "Name=tag:Role,Values=UnykornValidator" "Name=instance-state-name,Values=running" `
        --query "Reservations[*].Instances[*].[InstanceId,PublicIpAddress,State.Name,Tags[?Key=='Name'].Value|[0]]" `
        --output json 2>&1
    
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  ❌ AWS CLI error: $validatorQuery" -ForegroundColor Red
        Write-Host "  Run 'aws configure' to fix credentials`n" -ForegroundColor Yellow
        exit 1
    }
    
    $validators = ($validatorQuery | ConvertFrom-Json) | ForEach-Object { $_ } | Where-Object { $_ }
    $currentCount = $validators.Count
    
    Write-Host "  ✅ Found $currentCount running validators:" -ForegroundColor Green
    foreach ($v in $validators) {
        Write-Host "     - $($v[0]): $($v[1]) ($($v[3]))" -ForegroundColor Gray
    }
} catch {
    Write-Host "  ❌ Error querying validators: $_" -ForegroundColor Red
    exit 1
}

if ($currentCount -ge $TargetValidatorCount) {
    Write-Host "`n  ✅ Target met ($currentCount >= $TargetValidatorCount). No action needed.`n" -ForegroundColor Green
    exit 0
}

$needed = $TargetValidatorCount - $currentCount
Write-Host "`n  ⚠️  Need $needed additional validator(s)`n" -ForegroundColor Yellow

# ============================================================================
# STEP 2: FIND SPARE INSTANCES AVAILABLE FOR REUSE
# ============================================================================

Write-Host "[STEP 2/5] Searching for spare instances..." -ForegroundColor Yellow
Write-Host "  Looking for instances tagged:" -ForegroundColor Gray
Write-Host "    - Role=Spare" -ForegroundColor Gray
Write-Host "    - ReuseForValidator=true`n" -ForegroundColor Gray

try {
    # Query 1: Role=Spare
    $spareQuery1 = aws ec2 describe-instances `
        --region $Region `
        --filters "Name=tag:Role,Values=Spare" "Name=instance-state-name,Values=stopped,running" `
        --query "Reservations[*].Instances[*].[InstanceId,State.Name,PublicIpAddress,Tags[?Key=='Name'].Value|[0]]" `
        --output json 2>&1
    
    # Query 2: ReuseForValidator=true
    $spareQuery2 = aws ec2 describe-instances `
        --region $Region `
        --filters "Name=tag:ReuseForValidator,Values=true" "Name=instance-state-name,Values=stopped,running" `
        --query "Reservations[*].Instances[*].[InstanceId,State.Name,PublicIpAddress,Tags[?Key=='Name'].Value|[0]]" `
        --output json 2>&1
    
    $spares = @()
    
    if ($spareQuery1 -ne $null -and $spareQuery1 -ne "") {
        $parsed1 = ($spareQuery1 | ConvertFrom-Json) | ForEach-Object { $_ } | Where-Object { $_ }
        if ($parsed1) { $spares += $parsed1 }
    }
    
    if ($spareQuery2 -ne $null -and $spareQuery2 -ne "") {
        $parsed2 = ($spareQuery2 | ConvertFrom-Json) | ForEach-Object { $_ } | Where-Object { $_ }
        if ($parsed2) {
            # Deduplicate by InstanceId
            foreach ($inst in $parsed2) {
                if ($spares.Count -eq 0 -or ($spares | Where-Object { $_[0] -eq $inst[0] }).Count -eq 0) {
                    $spares += ,$inst
                }
            }
        }
    }
    
    Write-Host "  ✅ Found $($spares.Count) spare instance(s):" -ForegroundColor Green
    if ($spares.Count -eq 0) {
        Write-Host "     (None available)" -ForegroundColor Gray
    } else {
        foreach ($s in $spares) {
            Write-Host "     - $($s[0]): $($s[1]) ($($s[3]))" -ForegroundColor Gray
        }
    }
} catch {
    Write-Host "  ❌ Error querying spares: $_" -ForegroundColor Red
    $spares = @()
}

Write-Host ""

# ============================================================================
# STEP 3: REPURPOSE SPARE INSTANCES AS VALIDATORS
# ============================================================================

if ($spares.Count -gt 0) {
    Write-Host "[STEP 3/5] Repurposing spare instances as validators..." -ForegroundColor Yellow
    
    $repurposed = 0
    $maxToRepurpose = [Math]::Min($spares.Count, $needed)
    
    for ($i = 0; $i -lt $maxToRepurpose; $i++) {
        $inst = $spares[$i]
        $instanceId = $inst[0]
        $state = $inst[1]
        $name = $inst[3]
        
        Write-Host "`n  [$($i+1)/$maxToRepurpose] Processing $instanceId ($name)..." -ForegroundColor Cyan
        
        if ($DryRun) {
            Write-Host "    [DRY RUN] Would repurpose this instance" -ForegroundColor Yellow
            $repurposed++
            continue
        }
        
        # Start instance if stopped
        if ($state -eq "stopped") {
            Write-Host "    Starting instance..." -ForegroundColor Yellow
            aws ec2 start-instances --region $Region --instance-ids $instanceId | Out-Null
            
            if ($LASTEXITCODE -ne 0) {
                Write-Host "    ❌ Failed to start instance" -ForegroundColor Red
                continue
            }
            
            Write-Host "    Waiting for instance to reach 'running' state..." -ForegroundColor Yellow
            aws ec2 wait instance-running --region $Region --instance-ids $instanceId 2>&1 | Out-Null
            
            # Wait additional 30s for SSH to be ready
            Write-Host "    Waiting 30s for SSH to initialize..." -ForegroundColor Yellow
            Start-Sleep -Seconds 30
        }
        
        # Get fresh instance details (now that it's running)
        $freshQuery = aws ec2 describe-instances `
            --region $Region `
            --instance-ids $instanceId `
            --query "Reservations[0].Instances[0].[PublicIpAddress,PublicDnsName]" `
            --output json 2>&1
        
        $freshData = $freshQuery | ConvertFrom-Json
        $publicIp = $freshData[0]
        $publicDns = $freshData[1]
        
        if (-not $publicIp -and -not $publicDns) {
            Write-Host "    ❌ No public IP/DNS found. Instance may not have public networking." -ForegroundColor Red
            continue
        }
        
        $sshTarget = if ($publicIp) { $publicIp } else { $publicDns }
        
        Write-Host "    Public IP: $sshTarget" -ForegroundColor Gray
        
        # Upload validator deployment script
        Write-Host "    Uploading DEPLOY_VALIDATOR_2_AWS.sh..." -ForegroundColor Yellow
        
        $deployScript = Join-Path $PSScriptRoot "DEPLOY_VALIDATOR_2_AWS.sh"
        if (-not (Test-Path $deployScript)) {
            Write-Host "    ❌ DEPLOY_VALIDATOR_2_AWS.sh not found in script directory" -ForegroundColor Red
            continue
        }
        
        $scpCmd = "scp -o StrictHostKeyChecking=no -i `"$SSHKeyPath`" `"$deployScript`" ubuntu@${sshTarget}:/tmp/"
        Write-Host "    $scpCmd" -ForegroundColor DarkGray
        
        $scpResult = cmd /c $scpCmd 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Host "    ❌ SCP failed: $scpResult" -ForegroundColor Red
            continue
        }
        
        # Run validator deployment
        Write-Host "    Running validator deployment script..." -ForegroundColor Yellow
        
        $sshCmd = "ssh -o StrictHostKeyChecking=no -i `"$SSHKeyPath`" ubuntu@$sshTarget 'sudo bash /tmp/DEPLOY_VALIDATOR_2_AWS.sh'"
        Write-Host "    $sshCmd" -ForegroundColor DarkGray
        
        $sshResult = cmd /c $sshCmd 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Host "    ⚠️  Deployment script returned errors (may be non-fatal)" -ForegroundColor Yellow
            Write-Host "    Output: $sshResult" -ForegroundColor Gray
        } else {
            Write-Host "    ✅ Deployment complete" -ForegroundColor Green
        }
        
        # Tag as validator
        Write-Host "    Tagging as Role=UnykornValidator..." -ForegroundColor Yellow
        aws ec2 create-tags --region $Region --resources $instanceId --tags Key=Role,Value=UnykornValidator | Out-Null
        
        if ($LASTEXITCODE -eq 0) {
            Write-Host "    ✅ Instance $instanceId repurposed as validator" -ForegroundColor Green
            $repurposed++
        } else {
            Write-Host "    ❌ Failed to tag instance" -ForegroundColor Red
        }
    }
    
    $needed -= $repurposed
    Write-Host "`n  ✅ Repurposed $repurposed spare instance(s)`n" -ForegroundColor Green
} else {
    Write-Host "[STEP 3/5] No spare instances available for repurposing`n" -ForegroundColor Yellow
}

# ============================================================================
# STEP 4: CREATE NEW INSTANCES IF STILL NEEDED
# ============================================================================

if ($needed -gt 0) {
    Write-Host "[STEP 4/5] Still need $needed validator(s). Creating new instances..." -ForegroundColor Yellow
    
    if ($DryRun) {
        Write-Host "  [DRY RUN] Would create $needed new EC2 instances`n" -ForegroundColor Yellow
    } else {
        # Check if key pair exists
        $keyCheck = aws ec2 describe-key-pairs --region $Region --key-names $KeyPairName 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Host "  ❌ Key pair '$KeyPairName' not found in $Region" -ForegroundColor Red
            Write-Host "  Available key pairs:" -ForegroundColor Yellow
            aws ec2 describe-key-pairs --region $Region --query "KeyPairs[].KeyName" --output table
            Write-Host "`n  Create key pair or specify existing one with -KeyPairName parameter`n" -ForegroundColor Yellow
            exit 1
        }
        
        # Find Ubuntu 22.04 AMI
        Write-Host "  Finding Ubuntu 22.04 AMI..." -ForegroundColor Yellow
        $amiQuery = aws ec2 describe-images `
            --region $Region `
            --owners 099720109477 `
            --filters "Name=name,Values=ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*" `
            --query "Images | sort_by(@, &CreationDate) | [-1].ImageId" `
            --output text 2>&1
        
        if ($LASTEXITCODE -ne 0 -or -not $amiQuery) {
            Write-Host "  ❌ Failed to find Ubuntu AMI: $amiQuery" -ForegroundColor Red
            exit 1
        }
        
        $ami = $amiQuery.Trim()
        Write-Host "  ✅ Using AMI: $ami" -ForegroundColor Green
        
        # Create security group if needed
        Write-Host "  Checking for Unykorn security group..." -ForegroundColor Yellow
        $sgQuery = aws ec2 describe-security-groups `
            --region $Region `
            --filters "Name=group-name,Values=unykorn-validator-sg" `
            --query "SecurityGroups[0].GroupId" `
            --output text 2>&1
        
        if ($LASTEXITCODE -ne 0 -or $sgQuery -eq "None" -or $sgQuery -eq "") {
            Write-Host "  Creating security group..." -ForegroundColor Yellow
            
            $sgCreate = aws ec2 create-security-group `
                --region $Region `
                --group-name "unykorn-validator-sg" `
                --description "Unykorn Validator Network" `
                --output text 2>&1
            
            if ($LASTEXITCODE -ne 0) {
                Write-Host "  ❌ Failed to create security group: $sgCreate" -ForegroundColor Red
                exit 1
            }
            
            $securityGroup = $sgCreate.Trim()
            Write-Host "  ✅ Created security group: $securityGroup" -ForegroundColor Green
            
            # Add rules
            Write-Host "  Adding security group rules..." -ForegroundColor Yellow
            
            # SSH
            aws ec2 authorize-security-group-ingress --region $Region --group-id $securityGroup --protocol tcp --port 22 --cidr 0.0.0.0/0 | Out-Null
            # RPC
            aws ec2 authorize-security-group-ingress --region $Region --group-id $securityGroup --protocol tcp --port 8545 --cidr 0.0.0.0/0 | Out-Null
            # WebSocket
            aws ec2 authorize-security-group-ingress --region $Region --group-id $securityGroup --protocol tcp --port 8546 --cidr 0.0.0.0/0 | Out-Null
            # P2P
            aws ec2 authorize-security-group-ingress --region $Region --group-id $securityGroup --protocol tcp --port 30303 --cidr 0.0.0.0/0 | Out-Null
            aws ec2 authorize-security-group-ingress --region $Region --group-id $securityGroup --protocol udp --port 30303 --cidr 0.0.0.0/0 | Out-Null
            
            Write-Host "  ✅ Security group configured" -ForegroundColor Green
        } else {
            $securityGroup = $sgQuery.Trim()
            Write-Host "  ✅ Using existing security group: $securityGroup" -ForegroundColor Green
        }
        
        # Launch instances
        Write-Host "`n  Launching $needed instance(s)..." -ForegroundColor Yellow
        
        $launchResult = aws ec2 run-instances `
            --region $Region `
            --image-id $ami `
            --instance-type t3.medium `
            --key-name $KeyPairName `
            --security-group-ids $securityGroup `
            --count $needed `
            --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=Unykorn-Validator},{Key=Project,Value=Unykorn},{Key=Role,Value=UnykornValidator}]" `
            --block-device-mappings "DeviceName=/dev/sda1,Ebs={VolumeSize=100,VolumeType=gp3}" `
            --output json 2>&1
        
        if ($LASTEXITCODE -ne 0) {
            Write-Host "  ❌ Failed to launch instances: $launchResult" -ForegroundColor Red
            exit 1
        }
        
        $launched = $launchResult | ConvertFrom-Json
        $newInstances = $launched.Instances | ForEach-Object { $_.InstanceId }
        
        Write-Host "  ✅ Launched $($newInstances.Count) new validator(s):" -ForegroundColor Green
        foreach ($id in $newInstances) {
            Write-Host "     - $id" -ForegroundColor Gray
        }
        
        Write-Host "`n  ⏳ These instances will need manual configuration:" -ForegroundColor Yellow
        Write-Host "     1. Wait for instances to reach 'running' state (~2 min)" -ForegroundColor Gray
        Write-Host "     2. SSH to each and run DEPLOY_VALIDATOR_2_AWS.sh" -ForegroundColor Gray
        Write-Host "     3. Collect validator addresses" -ForegroundColor Gray
        Write-Host "     4. Propose validators via qbft_proposeValidatorVote RPC`n" -ForegroundColor Gray
    }
} else {
    Write-Host "[STEP 4/5] No new instances needed`n" -ForegroundColor Green
}

# ============================================================================
# STEP 5: SUMMARY
# ============================================================================

Write-Host "[STEP 5/5] Summary" -ForegroundColor Yellow

$finalQuery = aws ec2 describe-instances `
    --region $Region `
    --filters "Name=tag:Role,Values=UnykornValidator" "Name=instance-state-name,Values=running,pending" `
    --query "Reservations[*].Instances[*].[InstanceId,State.Name]" `
    --output json 2>&1

$finalValidators = ($finalQuery | ConvertFrom-Json) | ForEach-Object { $_ } | Where-Object { $_ }
$finalCount = $finalValidators.Count

Write-Host "`n╔══════════════════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║                          SCALING COMPLETE                                    ║" -ForegroundColor Cyan
Write-Host "╚══════════════════════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan

Write-Host "`nValidator Count:" -ForegroundColor White
Write-Host "  Before: $currentCount" -ForegroundColor Gray
Write-Host "  Target: $TargetValidatorCount" -ForegroundColor Gray
Write-Host "  After:  $finalCount" -ForegroundColor $(if ($finalCount -ge $TargetValidatorCount) { "Green" } else { "Yellow" })

if ($finalCount -ge $TargetValidatorCount) {
    Write-Host "`n✅ Target achieved!" -ForegroundColor Green
} else {
    Write-Host "`n⚠️  Still $($TargetValidatorCount - $finalCount) validator(s) short" -ForegroundColor Yellow
    Write-Host "   Manual configuration may be required for newly created instances`n" -ForegroundColor Gray
}

Write-Host "Next Steps:" -ForegroundColor White
Write-Host "  1. Verify all validators are running:" -ForegroundColor Gray
Write-Host "     aws ec2 describe-instances --region $Region --filters Name=tag:Role,Values=UnykornValidator`n" -ForegroundColor DarkGray
Write-Host "  2. Check validator synchronization:" -ForegroundColor Gray
Write-Host "     .\MAINNET_MONITOR.ps1`n" -ForegroundColor DarkGray
Write-Host "  3. Verify peer count (should be $($TargetValidatorCount - 1)):" -ForegroundColor Gray
Write-Host "     Invoke-WebRequest https://rpc.unykorn.org -Method POST -Body '{`"jsonrpc`":`"2.0`",`"method`":`"net_peerCount`",`"id`":1}'`n" -ForegroundColor DarkGray

Write-Host "════════════════════════════════════════════════════════════════════════════════`n" -ForegroundColor Cyan
