#!/bin/bash

###############################################################################
# DEPLOY_TLD_DASHBOARD.sh
# 
# Deploys Unykorn TLD Dashboard to AWS EC2 instance
# Integrates with existing Blockscout explorer
###############################################################################

set -e

echo "🦄 Unykorn TLD Dashboard Deployment"
echo "===================================="
echo ""

# Configuration
INSTANCE_IP="${1:-3.226.97.70}"
DASHBOARD_DIR="/home/ubuntu/tld-dashboard"
PM2_APP_NAME="unykorn-tld-dashboard"

echo "Target instance: $INSTANCE_IP"
echo "Dashboard directory: $DASHBOARD_DIR"
echo ""

# Check if SSH key exists
if [ ! -f "$HOME/donk x/donkx-fastrun.pem" ]; then
    echo "❌ SSH key not found at: $HOME/donk x/donkx-fastrun.pem"
    exit 1
fi

SSH_KEY="$HOME/donk x/donkx-fastrun.pem"
SSH_CMD="ssh -o StrictHostKeyChecking=no -i \"$SSH_KEY\" ubuntu@$INSTANCE_IP"

echo "📦 Step 1: Installing Node.js and PM2..."
$SSH_CMD << 'EOF'
    # Install Node.js 20 if not already installed
    if ! command -v node &> /dev/null; then
        curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
        sudo apt-get install -y nodejs
    fi
    
    # Install PM2 globally
    if ! command -v pm2 &> /dev/null; then
        sudo npm install -g pm2
    fi
    
    echo "✅ Node.js $(node --version)"
    echo "✅ npm $(npm --version)"
    echo "✅ PM2 $(pm2 --version)"
EOF

echo ""
echo "📤 Step 2: Copying dashboard files..."

# Create dashboard directory
$SSH_CMD "mkdir -p $DASHBOARD_DIR"

# Copy dashboard files
scp -o StrictHostKeyChecking=no -i "$SSH_KEY" -r \
    blockscout-tld-dashboard/* \
    ubuntu@$INSTANCE_IP:$DASHBOARD_DIR/

echo "✅ Files copied"
echo ""

echo "📋 Step 3: Copying config files..."

# Copy TLD and franchise configs
$SSH_CMD "mkdir -p $DASHBOARD_DIR/config"
scp -o StrictHostKeyChecking=no -i "$SSH_KEY" \
    config/tlds.json \
    ubuntu@$INSTANCE_IP:$DASHBOARD_DIR/config/

scp -o StrictHostKeyChecking=no -i "$SSH_KEY" \
    config/franchises.json \
    ubuntu@$INSTANCE_IP:$DASHBOARD_DIR/config/

echo "✅ Config files copied"
echo ""

echo "🔧 Step 4: Installing dependencies and building..."
$SSH_CMD << EOF
    cd $DASHBOARD_DIR
    
    # Install dependencies
    npm install
    
    # Create .env file
    cat > .env << 'ENVEOF'
NEXT_PUBLIC_RPC_URL=https://rpc.unykorn.org
NEXT_PUBLIC_TLD_REGISTRY=0x0000000000000000000000000000000000000000
NEXT_PUBLIC_TLD_MASTER_NFT=0x0000000000000000000000000000000000000000
NEXT_PUBLIC_FRANCHISE_NFT=0x0000000000000000000000000000000000000000
NEXT_PUBLIC_SUBPASS_NFT=0x0000000000000000000000000000000000000000
ENVEOF
    
    # Build production
    npm run build
    
    echo "✅ Build complete"
EOF

echo ""
echo "🚀 Step 5: Starting dashboard with PM2..."
$SSH_CMD << EOF
    cd $DASHBOARD_DIR
    
    # Stop existing instance if running
    pm2 stop $PM2_APP_NAME 2>/dev/null || true
    pm2 delete $PM2_APP_NAME 2>/dev/null || true
    
    # Start dashboard
    pm2 start npm --name $PM2_APP_NAME -- start
    pm2 save
    
    # Setup PM2 startup
    sudo env PATH=\$PATH:\$(which node) \$(which pm2) startup systemd -u ubuntu --hp /home/ubuntu
    
    echo "✅ Dashboard started"
    
    # Show status
    pm2 status
EOF

echo ""
echo "🌐 Step 6: Configuring nginx reverse proxy..."
$SSH_CMD << 'EOF'
    # Install nginx if not present
    if ! command -v nginx &> /dev/null; then
        sudo apt-get update
        sudo apt-get install -y nginx
    fi
    
    # Create nginx config for TLD dashboard
    sudo tee /etc/nginx/sites-available/tld-dashboard > /dev/null << 'NGINXEOF'
server {
    listen 80;
    server_name tld.scan.unykorn.org;

    location / {
        proxy_pass http://localhost:3001;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;
    }

    # API endpoints
    location /api/ {
        proxy_pass http://localhost:3001/api/;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        add_header Access-Control-Allow-Origin *;
        add_header Access-Control-Allow-Methods "GET, OPTIONS";
    }
}

# Also serve at /tld path on main explorer
server {
    listen 80;
    server_name scan.unykorn.org;

    location /tld {
        proxy_pass http://localhost:3001;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_cache_bypass $http_upgrade;
        
        # Rewrite rules
        rewrite ^/tld$ / break;
        rewrite ^/tld/(.*)$ /$1 break;
    }
}
NGINXEOF

    # Enable site
    sudo ln -sf /etc/nginx/sites-available/tld-dashboard /etc/nginx/sites-enabled/
    
    # Test nginx config
    sudo nginx -t
    
    # Reload nginx
    sudo systemctl reload nginx
    
    echo "✅ Nginx configured"
EOF

echo ""
echo "✅ Deployment Complete!"
echo ""
echo "========================================"
echo "📊 Access Dashboard:"
echo "========================================"
echo ""
echo "🌐 Main dashboard:"
echo "   http://$INSTANCE_IP:3001"
echo ""
echo "🔗 Via explorer path:"
echo "   http://$INSTANCE_IP/tld"
echo ""
echo "🌐 Subdomain (after DNS):"
echo "   http://tld.scan.unykorn.org"
echo ""
echo "========================================"
echo "📡 API Endpoints:"
echo "========================================"
echo ""
echo "GET http://$INSTANCE_IP:3001/api/tlds"
echo "GET http://$INSTANCE_IP:3001/api/tlds/ai"
echo "GET http://$INSTANCE_IP:3001/api/franchises"
echo ""
echo "========================================"
echo "🔧 Management Commands:"
echo "========================================"
echo ""
echo "# SSH to instance"
echo "ssh -i \"$SSH_KEY\" ubuntu@$INSTANCE_IP"
echo ""
echo "# View dashboard logs"
echo "pm2 logs $PM2_APP_NAME"
echo ""
echo "# Restart dashboard"
echo "pm2 restart $PM2_APP_NAME"
echo ""
echo "# Update contract addresses"
echo "vim $DASHBOARD_DIR/.env"
echo "pm2 restart $PM2_APP_NAME"
echo ""
echo "========================================"
echo "📝 Next Steps:"
echo "========================================"
echo ""
echo "1. Deploy TLD contracts to mainnet"
echo "2. Update .env with contract addresses:"
echo "   ssh -i \"$SSH_KEY\" ubuntu@$INSTANCE_IP"
echo "   cd $DASHBOARD_DIR"
echo "   vim .env  # Update addresses"
echo "   pm2 restart $PM2_APP_NAME"
echo ""
echo "3. Configure Cloudflare DNS:"
echo "   tld.scan.unykorn.org -> $INSTANCE_IP"
echo ""
echo "4. Add SSL certificate:"
echo "   sudo certbot --nginx -d tld.scan.unykorn.org"
echo ""
echo "5. Integrate into Blockscout UI"
echo ""
echo "========================================"
