# ========================================
# UNYKORN L1 - ACTIVATE EXPLORER NODE
# ========================================
# 
# This script:
# 1. Renames instances to canonical names
# 2. Creates unykorn-l1-public-sg security group
# 3. Attaches new SG to explorer instance
# 4. Starts the explorer instance
# 5. Deploys Blockscout + TLD Dashboard
#
# Prerequisites:
# - AWS credentials configured
# - Instance i-0a85c20a1e3eedc37 exists and is stopped
# - SSH key: donkx-prod.pem in ~/donk x/
#

$ErrorActionPreference = "Stop"

# Configuration
$VALIDATOR_INSTANCE = "i-0e2a5f8e56fdaa318"
$METRICS_INSTANCE = "i-03405016d426695d1"
$EXPLORER_INSTANCE = "i-0a85c20a1e3eedc37"
$EXPLORER_IP = "44.198.125.22"
$VALIDATOR_RPC = "http://3.226.97.70:8545"
$SSH_KEY = "$env:USERPROFILE\donk x\donkx-prod.pem"

Write-Host ""
Write-Host "======================================" -ForegroundColor Cyan
Write-Host "  UNYKORN L1 - EXPLORER ACTIVATION" -ForegroundColor Cyan
Write-Host "======================================" -ForegroundColor Cyan
Write-Host ""

# Step 1: Rename instances
Write-Host "🏷️  Step 1: Renaming instances to canonical names..." -ForegroundColor Cyan
try {
    aws ec2 create-tags --resources $VALIDATOR_INSTANCE --tags Key=Name,Value=unykorn-l1-validator-cluster 2>&1 | Out-Null
    Write-Host "  ✅ Validator cluster → unykorn-l1-validator-cluster" -ForegroundColor Green
    
    aws ec2 create-tags --resources $METRICS_INSTANCE --tags Key=Name,Value=unykorn-metrics-0 2>&1 | Out-Null
    Write-Host "  ✅ Metrics node → unykorn-metrics-0" -ForegroundColor Green
    
    aws ec2 create-tags --resources $EXPLORER_INSTANCE --tags Key=Name,Value=unykorn-l1-explorer 2>&1 | Out-Null
    Write-Host "  ✅ Explorer node → unykorn-l1-explorer" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  Instance renaming failed (may already be renamed)" -ForegroundColor Yellow
}

Write-Host ""

# Step 2: Get VPC ID
Write-Host "🔍 Step 2: Getting VPC ID..." -ForegroundColor Cyan
$vpcInfo = aws ec2 describe-instances --instance-ids $EXPLORER_INSTANCE --query 'Reservations[0].Instances[0].VpcId' --output text
$VPC_ID = $vpcInfo.Trim()
Write-Host "  ✅ VPC: $VPC_ID" -ForegroundColor Green

Write-Host ""

# Step 3: Create security group (if doesn't exist)
Write-Host "🔒 Step 3: Creating unykorn-l1-public-sg security group..." -ForegroundColor Cyan
$sgExists = aws ec2 describe-security-groups --filters "Name=group-name,Values=unykorn-l1-public-sg" --query 'SecurityGroups[0].GroupId' --output text 2>$null

if ($sgExists -and $sgExists -ne "None") {
    $SG_ID = $sgExists.Trim()
    Write-Host "  ✅ Security group already exists: $SG_ID" -ForegroundColor Green
} else {
    try {
        $sgJson = aws ec2 create-security-group `
            --group-name unykorn-l1-public-sg `
            --description "Unykorn L1 public-facing services (explorer, RPC mirror)" `
            --vpc-id $VPC_ID | ConvertFrom-Json
        
        $SG_ID = $sgJson.GroupId
        Write-Host "  ✅ Created: $SG_ID" -ForegroundColor Green
        
        # Add rules
        Write-Host "  📝 Adding security group rules..." -ForegroundColor Cyan
        
        # SSH from anywhere (or restrict to your IP)
        aws ec2 authorize-security-group-ingress `
            --group-id $SG_ID `
            --protocol tcp `
            --port 22 `
            --cidr 0.0.0.0/0 2>&1 | Out-Null
        Write-Host "    ✅ SSH (22)" -ForegroundColor Green
        
        # HTTP
        aws ec2 authorize-security-group-ingress `
            --group-id $SG_ID `
            --protocol tcp `
            --port 80 `
            --cidr 0.0.0.0/0 2>&1 | Out-Null
        Write-Host "    ✅ HTTP (80)" -ForegroundColor Green
        
        # HTTPS
        aws ec2 authorize-security-group-ingress `
            --group-id $SG_ID `
            --protocol tcp `
            --port 443 `
            --cidr 0.0.0.0/0 2>&1 | Out-Null
        Write-Host "    ✅ HTTPS (443)" -ForegroundColor Green
        
        # RPC (8545)
        aws ec2 authorize-security-group-ingress `
            --group-id $SG_ID `
            --protocol tcp `
            --port 8545 `
            --cidr 0.0.0.0/0 2>&1 | Out-Null
        Write-Host "    ✅ RPC (8545)" -ForegroundColor Green
        
        # Besu P2P (30303)
        aws ec2 authorize-security-group-ingress `
            --group-id $SG_ID `
            --protocol tcp `
            --port 30303 `
            --cidr 0.0.0.0/0 2>&1 | Out-Null
        Write-Host "    ✅ Besu P2P TCP (30303)" -ForegroundColor Green
        
        aws ec2 authorize-security-group-ingress `
            --group-id $SG_ID `
            --protocol udp `
            --port 30303 `
            --cidr 0.0.0.0/0 2>&1 | Out-Null
        Write-Host "    ✅ Besu P2P UDP (30303)" -ForegroundColor Green
        
    } catch {
        Write-Host "  ❌ Failed to create security group: $_" -ForegroundColor Red
        exit 1
    }
}

Write-Host ""

# Step 4: Attach security group to instance
Write-Host "🔗 Step 4: Attaching security group to explorer instance..." -ForegroundColor Cyan
try {
    # Get current security groups
    $currentSgs = aws ec2 describe-instances `
        --instance-ids $EXPLORER_INSTANCE `
        --query 'Reservations[0].Instances[0].SecurityGroups[*].GroupId' `
        --output text
    
    # Add new SG to the list (keep old ones to avoid breaking anything)
    $sgList = $currentSgs.Split() + $SG_ID | Select-Object -Unique
    $sgListString = $sgList -join " "
    
    aws ec2 modify-instance-attribute `
        --instance-id $EXPLORER_INSTANCE `
        --groups $sgList 2>&1 | Out-Null
    
    Write-Host "  ✅ Security groups: $sgListString" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  Security group attachment failed: $_" -ForegroundColor Yellow
}

Write-Host ""

# Step 5: Start the instance
Write-Host "🚀 Step 5: Starting explorer instance..." -ForegroundColor Cyan
Write-Host "  Instance: $EXPLORER_INSTANCE" -ForegroundColor White
Write-Host "  Elastic IP: $EXPLORER_IP" -ForegroundColor White

try {
    aws ec2 start-instances --instance-ids $EXPLORER_INSTANCE 2>&1 | Out-Null
    Write-Host "  ✅ Start command sent" -ForegroundColor Green
} catch {
    Write-Host "  ❌ Failed to start instance: $_" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "  ⏳ Waiting for instance to start (30 seconds)..." -ForegroundColor Yellow
Start-Sleep -Seconds 30

Write-Host ""

# Step 6: Wait for SSH
Write-Host "🔌 Step 6: Waiting for SSH connectivity..." -ForegroundColor Cyan

$maxAttempts = 10
$attempt = 0
$connected = $false

while ($attempt -lt $maxAttempts -and -not $connected) {
    $attempt++
    Write-Host "  Attempt $attempt/$maxAttempts..." -ForegroundColor White
    
    $sshTest = ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 -i "$SSH_KEY" ubuntu@$EXPLORER_IP "echo 'Connected'" 2>&1
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "  ✅ SSH connection successful!" -ForegroundColor Green
        $connected = $true
    } else {
        if ($attempt -lt $maxAttempts) {
            Write-Host "  ⏳ Not ready yet, waiting 10 seconds..." -ForegroundColor Yellow
            Start-Sleep -Seconds 10
        }
    }
}

if (-not $connected) {
    Write-Host ""
    Write-Host "  ❌ Could not establish SSH connection after $maxAttempts attempts" -ForegroundColor Red
    Write-Host ""
    Write-Host "Troubleshooting:" -ForegroundColor Yellow
    Write-Host "  1. Check instance is running in AWS Console" -ForegroundColor White
    Write-Host "  2. Verify security group allows SSH from your IP" -ForegroundColor White
    Write-Host "  3. Verify SSH key path: $SSH_KEY" -ForegroundColor White
    Write-Host "  4. Try manual SSH:" -ForegroundColor White
    Write-Host "     ssh -i `"$SSH_KEY`" ubuntu@$EXPLORER_IP" -ForegroundColor Yellow
    Write-Host ""
    exit 1
}

Write-Host ""

# Step 7: Install Docker
Write-Host "🐳 Step 7: Installing Docker..." -ForegroundColor Cyan

ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" ubuntu@$EXPLORER_IP @"
    # Check if docker exists
    if command -v docker &> /dev/null; then
        echo '  ✅ Docker already installed'
    else
        echo '  📦 Installing Docker...'
        curl -fsSL https://get.docker.com -o get-docker.sh
        sudo sh get-docker.sh
        sudo usermod -aG docker ubuntu
        echo '  ✅ Docker installed'
    fi
    
    # Install Docker Compose plugin
    echo '  📦 Installing Docker Compose plugin...'
    sudo apt-get update
    sudo apt-get install -y docker-compose-plugin
    echo '  ✅ Docker Compose plugin installed'
"@

Write-Host ""

# Step 8: Clean up old containers
Write-Host "🧹 Step 8: Cleaning up old containers..." -ForegroundColor Cyan

ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" ubuntu@$EXPLORER_IP @"
    echo '  🗑️  Stopping old containers...'
    sudo docker ps -aq | xargs -r sudo docker stop 2>/dev/null
    sudo docker ps -aq | xargs -r sudo docker rm 2>/dev/null
    echo '  ✅ Cleanup complete'
"@

Write-Host ""

# Step 9: Deploy Blockscout
Write-Host "🔍 Step 9: Deploying Blockscout..." -ForegroundColor Cyan

# Check if DEPLOY_SIMPLE_EXPLORER.sh exists
if (-not (Test-Path "DEPLOY_SIMPLE_EXPLORER.sh")) {
    Write-Host "  ❌ DEPLOY_SIMPLE_EXPLORER.sh not found in current directory" -ForegroundColor Red
    exit 1
}

# Upload script
Write-Host "  📤 Uploading deployment script..." -ForegroundColor White
scp -o StrictHostKeyChecking=no -i "$SSH_KEY" "DEPLOY_SIMPLE_EXPLORER.sh" ubuntu@${EXPLORER_IP}:/tmp/

# Edit script to point to validator RPC
Write-Host "  ✏️  Configuring RPC endpoint..." -ForegroundColor White
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" ubuntu@$EXPLORER_IP @"
    sed -i 's|http://localhost:8545|$VALIDATOR_RPC|g' /tmp/DEPLOY_SIMPLE_EXPLORER.sh
    chmod +x /tmp/DEPLOY_SIMPLE_EXPLORER.sh
"@

# Run deployment
Write-Host "  🚀 Running Blockscout deployment (this takes 2-3 minutes)..." -ForegroundColor White
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" ubuntu@$EXPLORER_IP "sudo bash /tmp/DEPLOY_SIMPLE_EXPLORER.sh"

Write-Host ""

# Step 10: Deploy TLD Dashboard
Write-Host "🎨 Step 10: Deploying TLD Dashboard..." -ForegroundColor Cyan

# Check if tld-dashboard exists
if (-not (Test-Path "tld-dashboard")) {
    Write-Host "  ⚠️  tld-dashboard not found, skipping..." -ForegroundColor Yellow
} else {
    Write-Host "  📦 Creating deployment package..." -ForegroundColor White
    
    # Create temp directory
    $tempDir = Join-Path $env:TEMP "tld-dashboard-deploy"
    if (Test-Path $tempDir) {
        Remove-Item $tempDir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $tempDir | Out-Null
    
    # Copy dashboard files (exclude node_modules, .next)
    Copy-Item "tld-dashboard\*" -Destination $tempDir -Recurse -Exclude @("node_modules", ".next", ".git")
    
    # Upload to server
    Write-Host "  📤 Uploading dashboard files..." -ForegroundColor White
    ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" ubuntu@$EXPLORER_IP "mkdir -p /tmp/tld-dashboard"
    scp -o StrictHostKeyChecking=no -i "$SSH_KEY" -r "$tempDir\*" ubuntu@${EXPLORER_IP}:/tmp/tld-dashboard/
    
    Remove-Item $tempDir -Recurse -Force
    
    # Install and build
    Write-Host "  🔨 Installing Node.js and building dashboard..." -ForegroundColor White
    ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" ubuntu@$EXPLORER_IP @"
        # Install Node.js 20
        if ! command -v node &> /dev/null; then
            echo '  📦 Installing Node.js 20...'
            curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
            sudo apt-get install -y nodejs
        fi
        
        # Install PM2 globally
        sudo npm install -g pm2
        
        # Move dashboard to /opt
        sudo rm -rf /opt/unykorn
        sudo mkdir -p /opt/unykorn
        sudo mv /tmp/tld-dashboard /opt/unykorn/tld-dashboard
        sudo chown -R ubuntu:ubuntu /opt/unykorn
        
        # Build and start
        cd /opt/unykorn/tld-dashboard
        npm install
        npm run build
        
        # Stop old instance if running
        pm2 delete unykorn-tld-dashboard 2>/dev/null || true
        
        # Start with PM2
        pm2 start npm --name unykorn-tld-dashboard -- start
        pm2 save
        pm2 startup | grep 'sudo' | bash
        
        echo '  ✅ Dashboard deployed and running on port 3001'
"@
}

Write-Host ""

# Step 11: Configure Nginx
Write-Host "🌐 Step 11: Configuring Nginx reverse proxy..." -ForegroundColor Cyan

ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" ubuntu@$EXPLORER_IP @"
    # Install nginx if not present
    if ! command -v nginx &> /dev/null; then
        echo '  📦 Installing Nginx...'
        sudo apt-get update
        sudo apt-get install -y nginx
    fi
    
    # Create nginx config
    echo '  ✏️  Creating nginx configuration...'
    sudo tee /etc/nginx/sites-available/unykorn > /dev/null <<'NGINXEOF'
server {
    listen 80;
    server_name $EXPLORER_IP scan.unykorn.org;
    
    # Blockscout frontend
    location / {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \\\$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \\\$host;
        proxy_cache_bypass \\\$http_upgrade;
        proxy_set_header X-Real-IP \\\$remote_addr;
        proxy_set_header X-Forwarded-For \\\$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \\\$scheme;
    }
    
    # Blockscout API
    location /api {
        proxy_pass http://localhost:4000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \\\$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \\\$host;
        proxy_cache_bypass \\\$http_upgrade;
    }
    
    # TLD Dashboard
    location /tld {
        proxy_pass http://localhost:3001;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \\\$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \\\$host;
        proxy_cache_bypass \\\$http_upgrade;
    }
}

# TLD subdomain
server {
    listen 80;
    server_name tld.scan.unykorn.org;
    
    location / {
        proxy_pass http://localhost:3001;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \\\$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \\\$host;
        proxy_cache_bypass \\\$http_upgrade;
    }
}
NGINXEOF

    # Enable site and restart nginx
    sudo ln -sf /etc/nginx/sites-available/unykorn /etc/nginx/sites-enabled/
    sudo rm -f /etc/nginx/sites-enabled/default
    sudo nginx -t
    sudo systemctl restart nginx
    sudo systemctl enable nginx
    
    echo '  ✅ Nginx configured and running'
"@

Write-Host ""
Write-Host "======================================" -ForegroundColor Green
Write-Host "  ✅ EXPLORER NODE ACTIVATED!" -ForegroundColor Green
Write-Host "======================================" -ForegroundColor Green
Write-Host ""

Write-Host "🌐 Access URLs:" -ForegroundColor Cyan
Write-Host "  • Blockscout Explorer: http://$EXPLORER_IP" -ForegroundColor White
Write-Host "  • TLD Dashboard: http://$EXPLORER_IP/tld" -ForegroundColor White
Write-Host "  • RPC Mirror: http://$EXPLORER_IP:8545" -ForegroundColor White
Write-Host ""

Write-Host "📋 Next Steps:" -ForegroundColor Cyan
Write-Host ""
Write-Host "  1. Update Cloudflare DNS:" -ForegroundColor White
Write-Host "     scan.unykorn.org     A    $EXPLORER_IP" -ForegroundColor Yellow
Write-Host "     tld.scan.unykorn.org A    $EXPLORER_IP" -ForegroundColor Yellow
Write-Host ""
Write-Host "  2. Stop old Blockscout on validator instance:" -ForegroundColor White
Write-Host "     ssh -i `"C:\Users\Kevan\donk x\donkx-fastrun.pem`" ubuntu@3.226.97.70" -ForegroundColor Yellow
Write-Host "     cd /root/blockscout && sudo docker compose down" -ForegroundColor Yellow
Write-Host ""
Write-Host "  3. Add SSL certificate:" -ForegroundColor White
Write-Host "     ssh -i `"$SSH_KEY`" ubuntu@$EXPLORER_IP" -ForegroundColor Yellow
Write-Host "     sudo certbot --nginx -d scan.unykorn.org -d tld.scan.unykorn.org" -ForegroundColor Yellow
Write-Host ""
Write-Host "  4. Deploy TLD contracts (when ready):" -ForegroundColor White
Write-Host "     npx hardhat run scripts/deploy/tld/01_deploy_tld_system.js --network unykorn" -ForegroundColor Yellow
Write-Host ""

Write-Host "🔧 Management Commands:" -ForegroundColor Cyan
Write-Host "  # View dashboard logs" -ForegroundColor White
Write-Host "  ssh -i `"$SSH_KEY`" ubuntu@$EXPLORER_IP 'pm2 logs unykorn-tld-dashboard'" -ForegroundColor Yellow
Write-Host ""
Write-Host "  # Restart services" -ForegroundColor White
Write-Host "  ssh -i `"$SSH_KEY`" ubuntu@$EXPLORER_IP 'pm2 restart unykorn-tld-dashboard'" -ForegroundColor Yellow
Write-Host ""
Write-Host "  # Check Blockscout status" -ForegroundColor White
Write-Host "  ssh -i `"$SSH_KEY`" ubuntu@$EXPLORER_IP 'sudo docker compose -f /home/ubuntu/blockscout/docker-compose.yml ps'" -ForegroundColor Yellow
Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
