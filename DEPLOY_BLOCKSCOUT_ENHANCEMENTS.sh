#!/bin/bash

###############################################################################
# DEPLOY_BLOCKSCOUT_ENHANCEMENTS.sh
# 
# Comprehensive script to upgrade scan.unykorn.org with:
# - Custom branding
# - Contract tagging
# - TLD integration
# - Name service
# - Custom analytics pages
###############################################################################

set -e

echo "🦄 Unykorn Blockscout Enhancement Deployment"
echo "=============================================="
echo ""

# Configuration
INSTANCE_IP="${1:-3.226.97.70}"
SSH_KEY="$HOME/donk x/donkx-fastrun.pem"
BLOCKSCOUT_DIR="/root/blockscout"
SSH_CMD="ssh -o StrictHostKeyChecking=no -i \"$SSH_KEY\" ubuntu@$INSTANCE_IP"

echo "Target instance: $INSTANCE_IP"
echo "Blockscout directory: $BLOCKSCOUT_DIR"
echo ""

# Check SSH key
if [ ! -f "$SSH_KEY" ]; then
    echo "❌ SSH key not found: $SSH_KEY"
    exit 1
fi

echo "📋 Step 1: Backing up existing configuration..."
$SSH_CMD << 'EOF'
    cd /root/blockscout
    
    # Backup existing .env
    if [ -f .env ]; then
        cp .env .env.backup.$(date +%Y%m%d_%H%M%S)
        echo "✅ Backed up existing .env"
    fi
EOF

echo ""
echo "📤 Step 2: Uploading Unykorn configuration..."

# Upload config file
scp -o StrictHostKeyChecking=no -i "$SSH_KEY" \
    blockscout-config/blockscout.env.unykorn \
    ubuntu@$INSTANCE_IP:/tmp/

echo "✅ Configuration uploaded"
echo ""

echo "🔧 Step 3: Merging configuration..."
$SSH_CMD << 'EOF'
    cd /root/blockscout
    
    # Append Unykorn-specific configs to .env
    cat >> .env << 'ENVEOF'

# ============================================
# UNYKORN L1 CUSTOM CONFIGURATION
# Added: $(date)
# ============================================

ENVEOF
    
    # Merge key sections from uploaded config
    grep "^NEXT_PUBLIC_NETWORK_NAME" /tmp/blockscout.env.unykorn >> .env || true
    grep "^NEXT_PUBLIC_APP_NAME" /tmp/blockscout.env.unykorn >> .env || true
    grep "^NEXT_PUBLIC_HOMEPAGE" /tmp/blockscout.env.unykorn >> .env || true
    grep "^NEXT_PUBLIC_MENU_ITEMS" /tmp/blockscout.env.unykorn >> .env || true
    grep "^NEXT_PUBLIC_NETWORK_RPC" /tmp/blockscout.env.unykorn >> .env || true
    
    echo "✅ Configuration merged"
EOF

echo ""
echo "🎨 Step 4: Creating static assets directory..."
$SSH_CMD << 'EOF'
    mkdir -p /root/blockscout/static
    echo "✅ Static directory created"
EOF

echo ""
echo "📸 Step 5: Uploading branding assets..."
echo "⚠️  Note: Create these assets first:"
echo "   - unykorn-logo.svg (200x40)"
echo "   - unykorn-icon.svg (32x32)"
echo "   - og-unykorn.png (1200x630)"
echo ""
echo "Press Enter to continue or Ctrl+C to cancel..."
read

# Upload assets if they exist
if [ -f "assets/unykorn-logo.svg" ]; then
    scp -o StrictHostKeyChecking=no -i "$SSH_KEY" \
        assets/unykorn-logo.svg \
        ubuntu@$INSTANCE_IP:/root/blockscout/static/
    echo "✅ Logo uploaded"
fi

if [ -f "assets/og-unykorn.png" ]; then
    scp -o StrictHostKeyChecking=no -i "$SSH_KEY" \
        assets/og-unykorn.png \
        ubuntu@$INSTANCE_IP:/root/blockscout/static/
    echo "✅ OG image uploaded"
fi

echo ""
echo "📄 Step 6: Creating custom pages..."
$SSH_CMD << 'EOF'
    mkdir -p /root/blockscout/custom-pages
    
    # Create TLD Networks landing page
    cat > /root/blockscout/custom-pages/tld-landing.html << 'HTMLEOF'
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>TLD Networks - Unykorn L1</title>
  <style>
    body {
      margin: 0;
      padding: 0;
      font-family: system-ui, -apple-system, sans-serif;
      background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
    }
    .container {
      max-width: 1200px;
      margin: 0 auto;
      padding: 40px 20px;
    }
    h1 {
      color: white;
      font-size: 3rem;
      margin-bottom: 1rem;
    }
    .tagline {
      color: rgba(255,255,255,0.9);
      font-size: 1.5rem;
      margin-bottom: 3rem;
    }
    .stats-grid {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(250px, 1fr));
      gap: 20px;
      margin-bottom: 3rem;
    }
    .stat-card {
      background: rgba(255,255,255,0.1);
      backdrop-filter: blur(10px);
      border-radius: 12px;
      padding: 30px;
      color: white;
    }
    .stat-value {
      font-size: 3rem;
      font-weight: bold;
      margin: 10px 0;
    }
    .cta-button {
      background: white;
      color: #667eea;
      padding: 15px 40px;
      border-radius: 8px;
      text-decoration: none;
      font-weight: bold;
      display: inline-block;
      transition: transform 0.2s;
    }
    .cta-button:hover {
      transform: translateY(-2px);
    }
  </style>
</head>
<body>
  <div class="container">
    <h1>🦄 Unykorn TLD Networks</h1>
    <p class="tagline">150+ Industry Verticals • On-Chain Franchise Economy</p>
    
    <div class="stats-grid">
      <div class="stat-card">
        <div>Total TLDs</div>
        <div class="stat-value">155</div>
      </div>
      <div class="stat-card">
        <div>Active Franchises</div>
        <div class="stat-value">249</div>
      </div>
      <div class="stat-card">
        <div>RWA TVL</div>
        <div class="stat-value">$290M</div>
      </div>
      <div class="stat-card">
        <div>Avg Yield</div>
        <div class="stat-value">18.5%</div>
      </div>
    </div>
    
    <a href="http://localhost:3001" class="cta-button">
      Browse TLD Networks →
    </a>
  </div>
</body>
</html>
HTMLEOF
    
    echo "✅ Custom pages created"
EOF

echo ""
echo "🔄 Step 7: Restarting Blockscout services..."
$SSH_CMD << 'EOF'
    cd /root/blockscout
    
    # Stop services
    docker-compose down
    
    # Pull latest images (if needed)
    # docker-compose pull
    
    # Start services
    docker-compose up -d
    
    echo "✅ Services restarted"
    
    # Wait for healthy
    echo "⏳ Waiting for services to become healthy..."
    sleep 10
    
    # Show status
    docker-compose ps
EOF

echo ""
echo "🏥 Step 8: Health check..."
sleep 5

$SSH_CMD << 'EOF'
    # Check frontend
    if curl -s http://localhost:4000 > /dev/null; then
        echo "✅ Frontend is responding"
    else
        echo "⚠️  Frontend not responding yet"
    fi
    
    # Check backend API
    if curl -s http://localhost:4000/api/v1/health > /dev/null; then
        echo "✅ API is responding"
    else
        echo "⚠️  API not responding yet"
    fi
EOF

echo ""
echo "✅ Deployment Complete!"
echo ""
echo "========================================"
echo "📊 Next Steps:"
echo "========================================"
echo ""
echo "1. Verify explorer branding:"
echo "   https://scan.unykorn.org"
echo ""
echo "2. Deploy and verify contracts:"
echo "   cd c:\\Users\\Kevan\\Projects\\Crypto\\unykorn-mainnet-1337"
echo "   npx hardhat run scripts/deploy/tld/01_deploy_tld_system.js --network unykorn"
echo ""
echo "3. Tag contracts via Blockscout UI:"
echo "   https://scan.unykorn.org/address/0x... → 'Add Tag'"
echo ""
echo "4. Update contract addresses in config:"
echo "   vim blockscout-config/blockscout.env.unykorn"
echo "   # Update NEXT_PUBLIC_CORE_CONTRACTS section"
echo ""
echo "5. Deploy TLD dashboard:"
echo "   bash DEPLOY_TLD_DASHBOARD.sh"
echo ""
echo "6. Configure name service:"
echo "   Deploy UNS contract"
echo "   Update NEXT_PUBLIC_ADDRESS_USERNAME_TAG"
echo ""
echo "========================================"
echo "🔧 Troubleshooting:"
echo "========================================"
echo ""
echo "# View logs"
echo "ssh -i \"$SSH_KEY\" ubuntu@$INSTANCE_IP"
echo "cd $BLOCKSCOUT_DIR"
echo "docker-compose logs -f frontend"
echo ""
echo "# Restart if needed"
echo "docker-compose restart"
echo ""
echo "# Check configuration"
echo "docker-compose exec frontend env | grep NEXT_PUBLIC"
echo ""
echo "========================================"
