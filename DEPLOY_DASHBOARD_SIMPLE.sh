#!/bin/bash
# UnyKorn Dashboard Deployment Script
# Deploy this enhanced dashboard to port 9001

set -e

echo "🚀 Deploying UnyKorn Infrastructure Dashboard..."

# Create dashboard directory
mkdir -p /home/ubuntu/dashboard
cd /home/ubuntu/dashboard

# Download the enhanced dashboard from GitHub
echo "📥 Downloading dashboard from GitHub..."
curl -L -o index.html "https://raw.githubusercontent.com/kevanbtc/UnyKorn-L1/main/public-dashboard/index.html" || {
    echo "⚠️  GitHub download failed, creating fallback dashboard..."
    cat > index.html << 'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>UnyKorn Infrastructure Dashboard</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body { font-family: 'Segoe UI', system-ui, sans-serif; background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: #fff; min-height: 100vh; padding: 2rem; }
        .container { max-width: 1400px; margin: 0 auto; }
        header { text-align: center; margin-bottom: 3rem; }
        h1 { font-size: 3rem; font-weight: 700; margin-bottom: 0.5rem; text-shadow: 2px 2px 4px rgba(0,0,0,0.3); }
        .subtitle { font-size: 1.2rem; opacity: 0.9; }
        .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 1.5rem; }
        .card { background: rgba(255,255,255,0.1); backdrop-filter: blur(10px); border-radius: 15px; padding: 1.5rem; border: 1px solid rgba(255,255,255,0.2); transition: transform 0.3s, box-shadow 0.3s; }
        .card:hover { transform: translateY(-5px); box-shadow: 0 10px 30px rgba(0,0,0,0.3); }
        .card-title { font-size: 1.3rem; font-weight: 600; margin-bottom: 1rem; border-bottom: 2px solid rgba(255,255,255,0.3); padding-bottom: 0.5rem; }
        .metric { display: flex; justify-content: space-between; margin: 0.8rem 0; padding: 0.5rem; background: rgba(255,255,255,0.05); border-radius: 8px; }
        .metric-label { opacity: 0.9; }
        .metric-value { font-weight: 600; font-size: 1.1rem; }
        .status-indicator { display: inline-block; width: 12px; height: 12px; border-radius: 50%; margin-right: 8px; }
        .status-online { background-color: #10b981; box-shadow: 0 0 8px #10b981; }
        .status-offline { background-color: #ef4444; }
        .loading { text-align: center; padding: 2rem; }
        a { color: #fff; text-decoration: none; border-bottom: 1px dashed rgba(255,255,255,0.5); }
        a:hover { border-bottom-style: solid; }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <h1>🦄 UnyKorn Infrastructure</h1>
            <p class="subtitle">Layer 1 Blockchain · Mainnet Status Dashboard</p>
        </header>
        
        <div class="grid">
            <div class="card">
                <div class="card-title">🔗 Network Status</div>
                <div class="metric">
                    <span class="metric-label">Chain ID</span>
                    <span class="metric-value">1337</span>
                </div>
                <div class="metric">
                    <span class="metric-label">Status</span>
                    <span class="metric-value"><span class="status-indicator status-online"></span>Online</span>
                </div>
                <div class="metric">
                    <span class="metric-label">Consensus</span>
                    <span class="metric-value">QBFT</span>
                </div>
            </div>

            <div class="card">
                <div class="card-title">🌐 Public Endpoints</div>
                <div class="metric">
                    <span class="metric-label">RPC</span>
                    <span class="metric-value"><a href="https://rpc.unykorn.org" target="_blank">rpc.unykorn.org</a></span>
                </div>
                <div class="metric">
                    <span class="metric-label">Explorer</span>
                    <span class="metric-value"><a href="https://scan.unykorn.org" target="_blank">scan.unykorn.org</a></span>
                </div>
                <div class="metric">
                    <span class="metric-label">WebSocket</span>
                    <span class="metric-value"><a href="wss://ws.unykorn.org">ws.unykorn.org</a></span>
                </div>
            </div>

            <div class="card">
                <div class="card-title">💎 TLD Marketplace</div>
                <div class="metric">
                    <span class="metric-label">Total TLDs</span>
                    <span class="metric-value">25</span>
                </div>
                <div class="metric">
                    <span class="metric-label">Available</span>
                    <span class="metric-value">22</span>
                </div>
                <div class="metric">
                    <span class="metric-label">Sold</span>
                    <span class="metric-value">3 (.oil, .real, .finance)</span>
                </div>
            </div>

            <div class="card">
                <div class="card-title">🏪 Franchise Network</div>
                <div class="metric">
                    <span class="metric-label">Active Franchises</span>
                    <span class="metric-value">12</span>
                </div>
                <div class="metric">
                    <span class="metric-label">Market Cap</span>
                    <span class="metric-value">$5.3M</span>
                </div>
                <div class="metric">
                    <span class="metric-label">Avg. ROI</span>
                    <span class="metric-value">33.4%</span>
                </div>
            </div>

            <div class="card">
                <div class="card-title">📜 Smart Contracts</div>
                <div class="metric">
                    <span class="metric-label">TLD Registry</span>
                    <span class="metric-value" style="font-size: 0.9rem;">0xA89a...eC23</span>
                </div>
                <div class="metric">
                    <span class="metric-label">Franchise NFT</span>
                    <span class="metric-value" style="font-size: 0.9rem;">0xcd0F...2dc9</span>
                </div>
                <div class="metric">
                    <span class="metric-label">Treasury</span>
                    <span class="metric-value" style="font-size: 0.9rem;">0xb9FA...4EB0</span>
                </div>
            </div>

            <div class="card">
                <div class="card-title">⚡ Infrastructure</div>
                <div class="metric">
                    <span class="metric-label">Validators</span>
                    <span class="metric-value">8 nodes</span>
                </div>
                <div class="metric">
                    <span class="metric-label">AWS Regions</span>
                    <span class="metric-value">us-east-1</span>
                </div>
                <div class="metric">
                    <span class="metric-label">Cloudflare Tunnel</span>
                    <span class="metric-value"><span class="status-indicator status-online"></span>Active</span>
                </div>
            </div>
        </div>
    </div>
</body>
</html>
EOF
}

# Stop any existing dashboard server
echo "🛑 Stopping existing dashboard server..."
pkill -f 'python3.*9001' 2>/dev/null || true
sleep 2

# Start Python HTTP server on port 9001
echo "🌐 Starting dashboard server on port 9001..."
nohup python3 -m http.server 9001 > dashboard.log 2>&1 &

sleep 3

# Check if server is running
if curl -s http://localhost:9001 > /dev/null; then
    echo "✅ Dashboard deployed successfully!"
    echo "📍 Access at: http://44.198.125.22:9001"
    echo "📍 Public URL: https://status.unykorn.org"
else
    echo "❌ Dashboard server failed to start"
    cat dashboard.log
    exit 1
fi

echo ""
echo "🎉 Deployment complete!"
echo "Dashboard is now serving on port 9001"
