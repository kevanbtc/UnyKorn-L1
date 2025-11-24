###############################################################################
# DEPLOY_TO_XRPL_TREASURY.ps1
# 
# Repurpose donkx-xrpl-treasury (i-0a85c20a1e3eedc37) for Unykorn Explorer
# 
# Instance: t3.large (2 vCPU, 8GB RAM)
# Elastic IP: 44.198.125.22
# Purpose: Blockscout + TLD Dashboard + Name Service
###############################################################################

$ErrorActionPreference = "Stop"

Write-Host "🦄 Unykorn Explorer Deployment to XRPL Treasury Instance" -ForegroundColor Cyan
Write-Host "=========================================================" -ForegroundColor Cyan
Write-Host ""

# Configuration
$INSTANCE_ID = "i-0a85c20a1e3eedc37"
$ELASTIC_IP = "44.198.125.22"
$SSH_KEY = "$env:USERPROFILE\donk x\donkx-prod.pem"
$VALIDATOR_RPC = "http://3.226.97.70:8545"

Write-Host "Instance ID: $INSTANCE_ID" -ForegroundColor Yellow
Write-Host "Elastic IP: $ELASTIC_IP" -ForegroundColor Yellow
Write-Host "SSH Key: donkx-prod.pem" -ForegroundColor Yellow
Write-Host ""

# Check if SSH key exists
if (-not (Test-Path $SSH_KEY)) {
    Write-Host "❌ SSH key not found: $SSH_KEY" -ForegroundColor Red
    Write-Host "Looking for alternative keys..." -ForegroundColor Yellow
    
    # Try donkx-fastrun key
    $SSH_KEY = "$env:USERPROFILE\donk x\donkx-fastrun.pem"
    if (Test-Path $SSH_KEY) {
        Write-Host "✅ Found alternative key: donkx-fastrun.pem" -ForegroundColor Green
    } else {
        Write-Host "❌ No valid SSH keys found!" -ForegroundColor Red
        exit 1
    }
}

Write-Host "📋 Step 1: Starting instance..." -ForegroundColor Cyan
Write-Host ""
Write-Host "Run this in AWS CLI or Console:" -ForegroundColor Yellow
Write-Host "  aws ec2 start-instances --instance-ids $INSTANCE_ID" -ForegroundColor White
Write-Host ""
Write-Host "Or use AWS Console:" -ForegroundColor Yellow
Write-Host "  1. Go to EC2 → Instances" -ForegroundColor White
Write-Host "  2. Select 'donkx-xrpl-treasury'" -ForegroundColor White
Write-Host "  3. Click Actions → Instance State → Start" -ForegroundColor White
Write-Host ""
$response = Read-Host "Press Enter once instance is RUNNING"

Write-Host ""
Write-Host "⏳ Waiting for instance to be fully ready (30 seconds)..." -ForegroundColor Yellow
Start-Sleep -Seconds 30

Write-Host ""
Write-Host "🔧 Step 2: Testing SSH connection..." -ForegroundColor Cyan
$sshTest = ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 -i "$SSH_KEY" ubuntu@$ELASTIC_IP "echo 'Connected'" 2>&1

if ($LASTEXITCODE -ne 0) {
    Write-Host "⚠️  Cannot connect yet. Waiting another 30 seconds..." -ForegroundColor Yellow
    Start-Sleep -Seconds 30
}

Write-Host ""
Write-Host "📦 Step 3: Installing Docker..." -ForegroundColor Cyan
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" ubuntu@$ELASTIC_IP @"
    # Update system
    sudo apt-get update
    
    # Install Docker
    if ! command -v docker &> /dev/null; then
        echo '🐋 Installing Docker...'
        curl -fsSL https://get.docker.com -o get-docker.sh
        sudo sh get-docker.sh
        sudo usermod -aG docker ubuntu
        echo '✅ Docker installed'
    else
        echo '✅ Docker already installed'
    fi
    
    # Install Docker Compose
    if ! docker compose version &> /dev/null; then
        echo '📦 Installing Docker Compose...'
        sudo apt-get install -y docker-compose-plugin
        echo '✅ Docker Compose installed'
    else
        echo '✅ Docker Compose already installed'
    fi
    
    # Clean up old containers (if any XRPL stuff)
    echo '🧹 Cleaning up old containers...'
    sudo docker stop `$(sudo docker ps -aq) 2>/dev/null || true
    sudo docker rm `$(sudo docker ps -aq) 2>/dev/null || true
    
    echo '✅ System prepared'
"@

Write-Host ""
Write-Host "📤 Step 4: Uploading Blockscout deployment script..." -ForegroundColor Cyan
scp -o StrictHostKeyChecking=no -i "$SSH_KEY" "DEPLOY_SIMPLE_EXPLORER.sh" ubuntu@${ELASTIC_IP}:/tmp/

Write-Host ""
Write-Host "🔨 Step 5: Deploying Blockscout..." -ForegroundColor Cyan
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" ubuntu@$ELASTIC_IP @"
    # Edit script to point to validator RPC
    sed -i 's|http://localhost:8545|$VALIDATOR_RPC|g' /tmp/DEPLOY_SIMPLE_EXPLORER.sh
    
    # Run deployment
    sudo bash /tmp/DEPLOY_SIMPLE_EXPLORER.sh
"@

Write-Host ""
Write-Host "📤 Step 6: Uploading TLD Dashboard..." -ForegroundColor Cyan

# Create temp directory
$tempDir = New-TemporaryFile | ForEach-Object { Remove-Item $_; New-Item -ItemType Directory -Path $_ }

# Copy dashboard files to temp
Copy-Item -Path "blockscout-tld-dashboard\*" -Destination $tempDir -Recurse -Force

# Copy config files
Copy-Item -Path "config\tlds.json" -Destination "$tempDir\config\" -Force
Copy-Item -Path "config\franchises.json" -Destination "$tempDir\config\" -Force

# Upload to server
scp -o StrictHostKeyChecking=no -i "$SSH_KEY" -r "$tempDir\*" ubuntu@${ELASTIC_IP}:/tmp/tld-dashboard/

Remove-Item $tempDir -Recurse -Force

Write-Host ""
Write-Host "🔨 Step 7: Installing and building TLD Dashboard..." -ForegroundColor Cyan
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" ubuntu@$ELASTIC_IP @"
    # Install Node.js 20
    if ! command -v node &> /dev/null; then
        echo '📦 Installing Node.js 20...'
        curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
        sudo apt-get install -y nodejs
    fi
    
    # Install PM2
    if ! command -v pm2 &> /dev/null; then
        echo '📦 Installing PM2...'
        sudo npm install -g pm2
    fi
    
    # Move dashboard to proper location
    sudo mkdir -p /opt/unykorn/tld-dashboard
    sudo mv /tmp/tld-dashboard/* /opt/unykorn/tld-dashboard/
    sudo chown -R ubuntu:ubuntu /opt/unykorn
    
    cd /opt/unykorn/tld-dashboard
    
    # Create .env file
    cat > .env << 'ENVEOF'
NEXT_PUBLIC_RPC_URL=$VALIDATOR_RPC
NEXT_PUBLIC_REGISTRY_ADDRESS=0x0000000000000000000000000000000000000000
NEXT_PUBLIC_TLD_MASTER_ADDRESS=0x0000000000000000000000000000000000000000
NEXT_PUBLIC_FRANCHISE_ADDRESS=0x0000000000000000000000000000000000000000
ENVEOF
    
    # Install dependencies and build
    echo '📦 Installing dependencies...'
    npm install
    
    echo '🔨 Building production app...'
    npm run build
    
    # Start with PM2
    echo '🚀 Starting dashboard...'
    pm2 delete unykorn-tld-dashboard 2>/dev/null || true
    pm2 start npm --name unykorn-tld-dashboard -- start
    pm2 save
    pm2 startup | tail -1 | sudo bash
    
    echo '✅ TLD Dashboard deployed'
"@

Write-Host ""
Write-Host "🌐 Step 8: Configuring Nginx reverse proxy..." -ForegroundColor Cyan
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" ubuntu@$ELASTIC_IP @"
    # Install nginx if not present
    if ! command -v nginx &> /dev/null; then
        sudo apt-get install -y nginx
    fi
    
    # Stop nginx temporarily
    sudo systemctl stop nginx
    
    # Create unified config
    sudo tee /etc/nginx/sites-available/unykorn > /dev/null << 'NGINXEOF'
server {
    listen 80 default_server;
    server_name $ELASTIC_IP scan.unykorn.org;
    
    # Blockscout frontend (main site)
    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host `$host;
        proxy_set_header X-Real-IP `$remote_addr;
        proxy_set_header X-Forwarded-For `$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto `$scheme;
    }
    
    # Blockscout API
    location /api {
        proxy_pass http://localhost:4000;
        proxy_set_header Host `$host;
        proxy_set_header X-Real-IP `$remote_addr;
    }
    
    # TLD Dashboard (subdomain-style via path)
    location /tld {
        proxy_pass http://localhost:3001;
        rewrite ^/tld$ / break;
        rewrite ^/tld/(.*)$ /`$1 break;
        proxy_set_header Host `$host;
        proxy_set_header X-Real-IP `$remote_addr;
    }
}

# Subdomain for TLD (if DNS configured)
server {
    listen 80;
    server_name tld.scan.unykorn.org;
    
    location / {
        proxy_pass http://localhost:3001;
        proxy_set_header Host `$host;
        proxy_set_header X-Real-IP `$remote_addr;
    }
}
NGINXEOF
    
    # Enable config
    sudo ln -sf /etc/nginx/sites-available/unykorn /etc/nginx/sites-enabled/default
    
    # Test and restart
    sudo nginx -t
    sudo systemctl start nginx
    sudo systemctl enable nginx
    
    echo '✅ Nginx configured'
"@

Write-Host ""
Write-Host "✅ DEPLOYMENT COMPLETE!" -ForegroundColor Green
Write-Host "========================" -ForegroundColor Green
Write-Host ""
Write-Host "🌐 Access Points:" -ForegroundColor Cyan
Write-Host "  Explorer:       http://$ELASTIC_IP" -ForegroundColor White
Write-Host "  TLD Dashboard:  http://$ELASTIC_IP/tld" -ForegroundColor White
Write-Host "  API:            http://$ELASTIC_IP/api" -ForegroundColor White
Write-Host ""
Write-Host "📋 Next Steps:" -ForegroundColor Cyan
Write-Host "  1. Update Cloudflare DNS:" -ForegroundColor White
Write-Host "     scan.unykorn.org     A    $ELASTIC_IP" -ForegroundColor Yellow
Write-Host "     tld.scan.unykorn.org A    $ELASTIC_IP" -ForegroundColor Yellow
Write-Host ""
Write-Host "  2. Deploy TLD contracts to mainnet:" -ForegroundColor White
Write-Host "     npx hardhat run scripts/deploy/tld/01_deploy_tld_system.js --network unykorn" -ForegroundColor Yellow
Write-Host ""
Write-Host "  3. Update dashboard .env with contract addresses:" -ForegroundColor White
Write-Host "     ssh -i `"$SSH_KEY`" ubuntu@$ELASTIC_IP" -ForegroundColor Yellow
Write-Host "     cd /opt/unykorn/tld-dashboard && vim .env" -ForegroundColor Yellow
Write-Host "     pm2 restart unykorn-tld-dashboard" -ForegroundColor Yellow
Write-Host ""
Write-Host "  4. Add SSL certificate:" -ForegroundColor White
Write-Host "     ssh -i `"$SSH_KEY`" ubuntu@$ELASTIC_IP" -ForegroundColor Yellow
Write-Host "     sudo certbot --nginx -d scan.unykorn.org -d tld.scan.unykorn.org" -ForegroundColor Yellow
Write-Host ""
Write-Host "🔧 Management Commands:" -ForegroundColor Cyan
Write-Host "  # View dashboard logs" -ForegroundColor White
Write-Host "  ssh -i `"$SSH_KEY`" ubuntu@$ELASTIC_IP 'pm2 logs unykorn-tld-dashboard'" -ForegroundColor Yellow
Write-Host ""
Write-Host "  # Restart services" -ForegroundColor White
Write-Host "  ssh -i `"$SSH_KEY`" ubuntu@$ELASTIC_IP 'pm2 restart unykorn-tld-dashboard'" -ForegroundColor Yellow
Write-Host ""
Write-Host "  # Check Blockscout status" -ForegroundColor White
Write-Host "  ssh -i `"$SSH_KEY`" ubuntu@$ELASTIC_IP 'sudo docker compose -f /home/ubuntu/blockscout/docker-compose.yml ps'" -ForegroundColor Yellow
Write-Host ""
Write-Host "=========================================================" -ForegroundColor Green
Write-Host "🦄 Unykorn Explorer is now running on dedicated hardware!" -ForegroundColor Green
Write-Host "=========================================================" -ForegroundColor Green
