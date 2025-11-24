#!/bin/bash
# Simple lightweight explorer using eth-netstats or similar
# Deploys at port 4000 for scan.unykorn.org

set -e

echo "============================================================"
echo "   DEPLOYING SIMPLE BLOCKCHAIN EXPLORER"
echo "   Target: http://3.226.97.70:4000 -> https://scan.unykorn.org"
echo "============================================================"

# Create directory
sudo mkdir -p /root/explorer
cd /root/explorer

# Create simple HTML explorer that uses ethers.js directly
sudo tee index.html > /dev/null << 'HTMLEOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Unykorn Mainnet Explorer</title>
    <script src="https://cdn.ethers.io/lib/ethers-5.7.2.umd.min.js"></script>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: #fff; }
        .container { max-width: 1200px; margin: 0 auto; padding: 20px; }
        .header { text-align: center; padding: 40px 0; }
        .header h1 { font-size: 3em; margin-bottom: 10px; text-shadow: 2px 2px 4px rgba(0,0,0,0.3); }
        .header p { font-size: 1.2em; opacity: 0.9; }
        .stats { display: grid; grid-template-columns: repeat(auto-fit, minmax(250px, 1fr)); gap: 20px; margin: 40px 0; }
        .stat-card { background: rgba(255,255,255,0.1); backdrop-filter: blur(10px); border-radius: 15px; padding: 25px; box-shadow: 0 8px 32px rgba(0,0,0,0.1); }
        .stat-card h3 { font-size: 0.9em; opacity: 0.8; margin-bottom: 10px; text-transform: uppercase; letter-spacing: 1px; }
        .stat-card .value { font-size: 2em; font-weight: bold; }
        .search-section { background: rgba(255,255,255,0.1); backdrop-filter: blur(10px); border-radius: 15px; padding: 30px; margin: 20px 0; }
        .search-input { width: 100%; padding: 15px; font-size: 1.1em; border: none; border-radius: 10px; background: rgba(255,255,255,0.9); color: #333; }
        .search-input:focus { outline: 2px solid #fff; }
        .btn { background: rgba(255,255,255,0.2); color: #fff; border: 2px solid #fff; padding: 12px 30px; border-radius: 10px; cursor: pointer; font-size: 1em; margin: 10px 5px; transition: all 0.3s; }
        .btn:hover { background: rgba(255,255,255,0.3); transform: translateY(-2px); }
        .result { background: rgba(255,255,255,0.1); backdrop-filter: blur(10px); border-radius: 15px; padding: 25px; margin: 20px 0; max-height: 600px; overflow-y: auto; }
        .result pre { background: rgba(0,0,0,0.3); padding: 15px; border-radius: 10px; overflow-x: auto; white-space: pre-wrap; word-wrap: break-word; }
        .loading { text-align: center; padding: 40px; font-size: 1.2em; }
        .error { background: rgba(255,0,0,0.2); padding: 15px; border-radius: 10px; margin: 10px 0; }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🦄 Unykorn Mainnet</h1>
            <p>Blockchain Explorer | Chain ID 1337</p>
        </div>

        <div class="stats">
            <div class="stat-card">
                <h3>Latest Block</h3>
                <div class="value" id="blockNumber">Loading...</div>
            </div>
            <div class="stat-card">
                <h3>Network</h3>
                <div class="value">Chain 1337</div>
            </div>
            <div class="stat-card">
                <h3>Block Time</h3>
                <div class="value">~2 sec</div>
            </div>
            <div class="stat-card">
                <h3>Consensus</h3>
                <div class="value">QBFT</div>
            </div>
        </div>

        <div class="search-section">
            <h2>Search</h2>
            <input type="text" id="searchInput" class="search-input" placeholder="Enter block number, tx hash, or address...">
            <div style="margin-top: 15px;">
                <button class="btn" onclick="searchBlock()">Get Block</button>
                <button class="btn" onclick="searchTransaction()">Get Transaction</button>
                <button class="btn" onclick="searchAddress()">Get Balance</button>
            </div>
        </div>

        <div id="result" class="result" style="display:none;"></div>
    </div>

    <script>
        const provider = new ethers.providers.JsonRpcProvider('http://3.226.97.70:8545');
        
        async function updateStats() {
            try {
                const blockNumber = await provider.getBlockNumber();
                document.getElementById('blockNumber').textContent = blockNumber.toLocaleString();
            } catch (error) {
                document.getElementById('blockNumber').textContent = 'Error';
                console.error(error);
            }
        }

        async function searchBlock() {
            const input = document.getElementById('searchInput').value.trim();
            const resultDiv = document.getElementById('result');
            resultDiv.style.display = 'block';
            resultDiv.innerHTML = '<div class="loading">Loading block...</div>';
            
            try {
                const blockNumber = input ? parseInt(input) : 'latest';
                const block = await provider.getBlock(blockNumber);
                
                resultDiv.innerHTML = `
                    <h3>Block #${block.number}</h3>
                    <pre>${JSON.stringify(block, null, 2)}</pre>
                `;
            } catch (error) {
                resultDiv.innerHTML = `<div class="error">Error: ${error.message}</div>`;
            }
        }

        async function searchTransaction() {
            const input = document.getElementById('searchInput').value.trim();
            const resultDiv = document.getElementById('result');
            resultDiv.style.display = 'block';
            resultDiv.innerHTML = '<div class="loading">Loading transaction...</div>';
            
            try {
                const tx = await provider.getTransaction(input);
                const receipt = await provider.getTransactionReceipt(input);
                
                resultDiv.innerHTML = `
                    <h3>Transaction</h3>
                    <pre>${JSON.stringify({transaction: tx, receipt: receipt}, null, 2)}</pre>
                `;
            } catch (error) {
                resultDiv.innerHTML = `<div class="error">Error: ${error.message}</div>`;
            }
        }

        async function searchAddress() {
            const input = document.getElementById('searchInput').value.trim();
            const resultDiv = document.getElementById('result');
            resultDiv.style.display = 'block';
            resultDiv.innerHTML = '<div class="loading">Loading address...</div>';
            
            try {
                const balance = await provider.getBalance(input);
                const txCount = await provider.getTransactionCount(input);
                
                resultDiv.innerHTML = `
                    <h3>Address: ${input}</h3>
                    <pre>${JSON.stringify({
                        address: input,
                        balance: ethers.utils.formatEther(balance) + ' ETH',
                        transactionCount: txCount
                    }, null, 2)}</pre>
                `;
            } catch (error) {
                resultDiv.innerHTML = `<div class="error">Error: ${error.message}</div>`;
            }
        }

        // Update stats every 10 seconds
        updateStats();
        setInterval(updateStats, 10000);
    </script>
</body>
</html>
HTMLEOF

# Create nginx config
sudo tee nginx.conf > /dev/null << 'NGINXEOF'
events {
    worker_connections 1024;
}

http {
    include /etc/nginx/mime.types;
    default_type application/octet-stream;

    server {
        listen 4000;
        server_name _;
        
        root /usr/share/nginx/html;
        index index.html;

        location / {
            try_files $uri $uri/ /index.html;
        }

        # CORS for RPC calls
        add_header 'Access-Control-Allow-Origin' '*' always;
        add_header 'Access-Control-Allow-Methods' 'GET, POST, OPTIONS' always;
        add_header 'Access-Control-Allow-Headers' 'Origin, Content-Type, Accept, Authorization' always;
    }
}
NGINXEOF

# Stop any existing containers
sudo docker stop simple-explorer 2>/dev/null || true
sudo docker rm simple-explorer 2>/dev/null || true

# Run nginx with our HTML
sudo docker run -d \
    --name simple-explorer \
    --restart unless-stopped \
    -p 4000:4000 \
    -v /root/explorer/index.html:/usr/share/nginx/html/index.html:ro \
    -v /root/explorer/nginx.conf:/etc/nginx/nginx.conf:ro \
    nginx:alpine

echo ""
echo "============================================================"
echo "   EXPLORER DEPLOYED SUCCESSFULLY"
echo "============================================================"
echo ""
echo "Local URL:  http://3.226.97.70:4000"
echo "Public URL: https://scan.unykorn.org (via Cloudflare tunnel)"
echo ""
echo "Stop: sudo docker stop simple-explorer"
echo "Logs: sudo docker logs -f simple-explorer"
echo "============================================================"
