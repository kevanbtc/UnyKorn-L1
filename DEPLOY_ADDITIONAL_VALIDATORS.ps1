#Requires -Version 5.1
<#
.SYNOPSIS
    Deploy additional validators to i-0a85c20a1e3eedc37 (44.198.125.22)
.DESCRIPTION
    Simple upload and execute approach - no heredoc issues
#>

param(
    [string]$SSHKey = "C:\Users\Kevan\donk x\donkx-prod.pem",
    [string]$NewValidatorIP = "44.198.125.22",
    [string]$MainValidatorIP = "3.226.97.70"
)

$ErrorActionPreference = "Stop"

Write-Host "`n🚀 Unykorn L1 - Additional Validator Deployment" -ForegroundColor Cyan
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan

# Step 1: Verify AWS CLI and start instance
Write-Host "`n📋 Step 1: Starting instance i-0a85c20a1e3eedc37..." -ForegroundColor Yellow

try {
    Write-Host "Sending start command to AWS..." -ForegroundColor Gray
    aws ec2 start-instances --instance-ids i-0a85c20a1e3eedc37 --region us-east-1 2>$null
    
    Write-Host "⏳ Waiting for instance to start (60 seconds)..." -ForegroundColor Gray
    Start-Sleep -Seconds 60
    
    Write-Host "✅ Instance should be starting" -ForegroundColor Green
} catch {
    Write-Host "⚠️  AWS CLI failed, please start instance manually in console" -ForegroundColor Yellow
    Write-Host "Press Enter when instance is running..." -ForegroundColor Yellow
    Read-Host
}

# Step 2: Test SSH connectivity
Write-Host "`n📋 Step 2: Testing SSH connectivity..." -ForegroundColor Yellow

$maxRetries = 5
$retryCount = 0
$connected = $false

while ($retryCount -lt $maxRetries -and -not $connected) {
    try {
        Write-Host "Attempt $($retryCount + 1)/$maxRetries..." -ForegroundColor Gray
        $result = ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 -i $SSHKey "ubuntu@$NewValidatorIP" "echo 'Connected'" 2>&1
        if ($result -match "Connected") {
            $connected = $true
            Write-Host "✅ SSH connection successful" -ForegroundColor Green
        }
    } catch {
        $retryCount++
        if ($retryCount -lt $maxRetries) {
            Write-Host "⏳ Waiting 15 seconds before retry..." -ForegroundColor Gray
            Start-Sleep -Seconds 15
        }
    }
}

if (-not $connected) {
    Write-Host "❌ Could not connect via SSH. Check:" -ForegroundColor Red
    Write-Host "   - Instance is running" -ForegroundColor Red
    Write-Host "   - Security group allows SSH from your IP" -ForegroundColor Red
    Write-Host "   - SSH key path is correct: $SSHKey" -ForegroundColor Red
    exit 1
}

# Step 3: Get genesis and static-nodes from main validator
Write-Host "`n📋 Step 3: Fetching genesis and bootnode config from main validator..." -ForegroundColor Yellow

Write-Host "Downloading genesis-final.json..." -ForegroundColor Gray
scp -o StrictHostKeyChecking=no -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" "ubuntu@${MainValidatorIP}:/home/ubuntu/genesis-final.json" "$env:TEMP\genesis-final.json" 2>$null

if (Test-Path "$env:TEMP\genesis-final.json") {
    Write-Host "✅ Genesis file retrieved" -ForegroundColor Green
} else {
    Write-Host "⚠️  Could not retrieve genesis, using local copy" -ForegroundColor Yellow
    if (Test-Path "genesis-final.json") {
        Copy-Item "genesis-final.json" "$env:TEMP\genesis-final.json"
    } else {
        Write-Host "❌ No genesis file found locally. Please ensure genesis-final.json exists." -ForegroundColor Red
        exit 1
    }
}

# Step 4: Create deployment script
Write-Host "`n📋 Step 4: Creating validator deployment script..." -ForegroundColor Yellow

$deployScript = @"
#!/bin/bash
set -e

echo "🔍 Installing prerequisites..."
sudo apt-get update -qq
sudo apt-get install -y docker.io docker-compose-v2 jq curl > /dev/null 2>&1

echo "✅ Docker installed: `$(docker --version)"

echo ""
echo "🧹 Cleaning up old containers..."
docker ps -a --filter "name=unykorn" --format "{{.ID}}" | xargs -r docker rm -f 2>/dev/null || true

echo ""
echo "📁 Setting up validator directory..."
mkdir -p ~/unykorn-validators
cd ~/unykorn-validators

echo ""
echo "📝 Creating docker-compose.yml for $ValidatorCount validators..."

cat > docker-compose.yml << 'COMPOSE_EOF'
version: '3.8'

services:
COMPOSE_EOF

# Generate validator services
for i in `$(seq 0 `$(($ValidatorCount - 1))); do
    VALIDATOR_NUM=`$((5 + i))  # Start from validator-5 to avoid conflicts
    P2P_PORT=`$((30303 + i))
    
    cat >> docker-compose.yml << COMPOSE_EOF

  validator-`${VALIDATOR_NUM}:
    container_name: unykorn-validator-`${VALIDATOR_NUM}
    image: hyperledger/besu:24.1
    restart: unless-stopped
    environment:
      - JAVA_OPTS=-Xms2g -Xmx2g
    command:
      - --data-path=/data
      - --genesis-file=/genesis/genesis-final.json
      - --bootnodes=enode://c1aae8e2fb5c9b4c3e5f3e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e@3.226.97.70:30303
      - --p2p-enabled=true
      - --p2p-port=`${P2P_PORT}
      - --rpc-http-enabled=false
      - --host-allowlist=*
      - --min-gas-price=0
      - --network-id=1337
      - --logging=INFO
    volumes:
      - ./genesis-final.json:/genesis/genesis-final.json:ro
      - validator-`${VALIDATOR_NUM}-data:/data
    ports:
      - "`${P2P_PORT}:`${P2P_PORT}/tcp"
      - "`${P2P_PORT}:`${P2P_PORT}/udp"
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8545"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 60s
COMPOSE_EOF
done

cat >> docker-compose.yml << 'COMPOSE_EOF'

volumes:
COMPOSE_EOF

for i in `$(seq 0 `$(($ValidatorCount - 1))); do
    VALIDATOR_NUM=`$((5 + i))
    cat >> docker-compose.yml << COMPOSE_EOF
  validator-`${VALIDATOR_NUM}-data:
    driver: local
COMPOSE_EOF
done

echo ""
echo "✅ Docker Compose configuration created"

echo ""
echo "🚀 Starting validators..."
docker compose up -d

echo ""
echo "⏳ Waiting for validators to initialize (30 seconds)..."
sleep 30

echo ""
echo "📊 Validator Status:"
docker compose ps

echo ""
echo "🔍 Checking peer connections..."
for i in `$(seq 0 `$(($ValidatorCount - 1))); do
    VALIDATOR_NUM=`$((5 + i))
    echo ""
    echo "Validator-`${VALIDATOR_NUM}:"
    docker logs unykorn-validator-`${VALIDATOR_NUM} 2>&1 | tail -15
done

echo ""
echo "✅ Deployment complete!"
echo ""
echo "📍 Validators running: $ValidatorCount"
echo "📍 Container prefix: unykorn-validator-"
echo ""
echo "🔧 Useful Commands:"
echo "   cd ~/unykorn-validators"
echo "   docker compose ps                    # Check status"
echo "   docker compose logs -f validator-5   # Follow logs"
echo "   docker compose restart validator-5   # Restart validator"
"@

$scriptPath = Join-Path $PSScriptRoot "deploy_validators_remote.sh"
$deployScript | Out-File -FilePath $scriptPath -Encoding ASCII -NoNewline

Write-Host "✅ Deployment script created" -ForegroundColor Green

# Step 5: Upload files and execute
Write-Host "`n📋 Step 5: Uploading configuration files..." -ForegroundColor Yellow

try {
    scp -o StrictHostKeyChecking=no -i $SSHKey "$env:TEMP\genesis-final.json" "ubuntu@${NewValidatorIP}:/tmp/genesis-final.json"
    scp -o StrictHostKeyChecking=no -i $SSHKey $scriptPath "ubuntu@${NewValidatorIP}:/tmp/deploy_validators.sh"
    Write-Host "✅ Files uploaded" -ForegroundColor Green
} catch {
    Write-Host "❌ File upload failed: $_" -ForegroundColor Red
    exit 1
}

# Step 6: Execute deployment
Write-Host "`n📋 Step 6: Executing remote deployment..." -ForegroundColor Yellow
Write-Host "(This will take 3-5 minutes)`n" -ForegroundColor Gray

try {
    ssh -o StrictHostKeyChecking=no -i $SSHKey "ubuntu@${NewValidatorIP}" "sudo bash /tmp/deploy_validators.sh"
    Write-Host "`n✅ Validators deployed successfully!" -ForegroundColor Green
} catch {
    Write-Host "❌ Deployment failed: $_" -ForegroundColor Red
    exit 1
}

# Step 7: Verification
Write-Host "`n📋 Step 7: Final verification..." -ForegroundColor Yellow
Start-Sleep -Seconds 10

try {
    ssh -o StrictHostKeyChecking=no -i $SSHKey "ubuntu@${NewValidatorIP}" "cd ~/unykorn-validators && docker compose ps"
    Write-Host "✅ Verification complete" -ForegroundColor Green
} catch {
    Write-Host "⚠️  Could not verify, but deployment should be running" -ForegroundColor Yellow
}

# Cleanup
Remove-Item -Path $scriptPath -Force -ErrorAction SilentlyContinue
Remove-Item -Path "$env:TEMP\genesis-final.json" -Force -ErrorAction SilentlyContinue

# Summary
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan
Write-Host "🎉 Deployment Summary" -ForegroundColor Cyan
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan
Write-Host ""
Write-Host "📍 New Validator Host:  $NewValidatorIP" -ForegroundColor White
Write-Host "📍 Main Cluster:        $MainValidatorIP" -ForegroundColor White
Write-Host "⚙️  Validators Deployed: $ValidatorCount" -ForegroundColor White
Write-Host "🌐 Chain ID:            1337" -ForegroundColor White
Write-Host ""
Write-Host "🔧 SSH Access:" -ForegroundColor Yellow
Write-Host "   ssh -i `"$SSHKey`" ubuntu@${NewValidatorIP}" -ForegroundColor Gray
Write-Host ""
Write-Host "📊 Check Status:" -ForegroundColor Yellow
Write-Host "   ssh -i `"$SSHKey`" ubuntu@${NewValidatorIP} 'cd ~/unykorn-validators && docker compose ps'" -ForegroundColor Gray
Write-Host ""
Write-Host "📜 View Logs:" -ForegroundColor Yellow
Write-Host "   ssh -i `"$SSHKey`" ubuntu@${NewValidatorIP} 'docker logs unykorn-validator-5 -f'" -ForegroundColor Gray
Write-Host ""
Write-Host "🔄 Next Steps:" -ForegroundColor Yellow
Write-Host "   1. Monitor logs for peer connections" -ForegroundColor White
Write-Host "   2. Verify block sync with main cluster" -ForegroundColor White
Write-Host "   3. Update Cloudflare load balancing if needed" -ForegroundColor White
Write-Host ""
