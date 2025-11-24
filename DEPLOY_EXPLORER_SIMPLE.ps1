#Requires -Version 5.1
<#
.SYNOPSIS
    Deploy Blockscout Explorer to i-0a85c20a1e3eedc37 (44.198.125.22)
.DESCRIPTION
    Simple deployment script that avoids PowerShell heredoc issues by:
    1. Creating bash script locally
    2. Uploading to target server
    3. Executing remotely
#>

param(
    [string]$SSHKey = "C:\Users\Kevan\donk x\donkx-fastrun.pem",
    [string]$ExplorerIP = "44.198.125.22",
    [string]$ValidatorRPC = "http://3.226.97.70:8545"
)

$ErrorActionPreference = "Stop"

Write-Host "`n🚀 Unykorn L1 Explorer Deployment" -ForegroundColor Cyan
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan

# Step 1: Create deployment script locally
Write-Host "`n📝 Creating deployment script..." -ForegroundColor Yellow

$bashScript = @"
#!/bin/bash
set -e

echo "🔍 Checking prerequisites..."
command -v docker >/dev/null 2>&1 || { echo "❌ Docker not found"; exit 1; }
command -v docker-compose >/dev/null 2>&1 || command -v docker compose >/dev/null 2>&1 || { echo "❌ Docker Compose not found"; exit 1; }

echo "✅ Docker found: `$(docker --version)"
echo "✅ Docker Compose found"

echo ""
echo "🧹 Cleaning up old containers..."
sudo docker ps -a --filter "name=blockscout" --format "{{.ID}}" | xargs -r sudo docker rm -f || true

echo ""
echo "📦 Creating deployment directory..."
sudo mkdir -p /root/blockscout
cd /root/blockscout

echo ""
echo "📝 Writing docker-compose.yml..."
cat > docker-compose.yml << 'COMPOSE_EOF'
version: '3.8'

services:
  postgres:
    container_name: blockscout-postgres
    image: postgres:14-alpine
    restart: unless-stopped
    environment:
      POSTGRES_DB: blockscout
      POSTGRES_USER: blockscout
      POSTGRES_PASSWORD: blockscout_secure_password
    volumes:
      - postgres-data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U blockscout"]
      interval: 10s
      timeout: 5s
      retries: 5

  blockscout:
    container_name: blockscout-app
    image: blockscout/blockscout:latest
    restart: unless-stopped
    depends_on:
      postgres:
        condition: service_healthy
    environment:
      ETHEREUM_JSONRPC_VARIANT: geth
      ETHEREUM_JSONRPC_HTTP_URL: $ValidatorRPC
      ETHEREUM_JSONRPC_TRACE_URL: $ValidatorRPC
      ETHEREUM_JSONRPC_WS_URL: ws://3.226.97.70:8546
      DATABASE_URL: postgresql://blockscout:blockscout_secure_password@postgres:5432/blockscout
      ECTO_USE_SSL: "false"
      SECRET_KEY_BASE: `$(openssl rand -base64 64 | tr -d '\n')
      CHAIN_ID: "1337"
      SUBNETWORK: "Unykorn L1 Mainnet"
      COIN: "ETH"
      LOGO: "/images/blockscout_logo.svg"
      LOGO_FOOTER: "/images/blockscout_logo.svg"
      SUPPORTED_CHAINS: "[]"
      SHOW_TESTNET_LABEL: "false"
      BLOCKSCOUT_HOST: explorer.unykorn.org
      BLOCKSCOUT_PROTOCOL: https
      PORT: "4000"
      DISABLE_INDEXER: "false"
      INDEXER_DISABLE_PENDING_TRANSACTIONS_FETCHER: "false"
      INDEXER_MEMORY_LIMIT: "2"
      POOL_SIZE: "30"
      POOL_SIZE_API: "10"
    ports:
      - "4000:4000"
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:4000/api/v1/health/liveness"]
      interval: 30s
      timeout: 10s
      retries: 3

volumes:
  postgres-data:
    driver: local

networks:
  default:
    name: blockscout-network
COMPOSE_EOF

echo ""
echo "🚀 Starting Blockscout..."
sudo docker compose up -d

echo ""
echo "⏳ Waiting for services to initialize (60s)..."
sleep 60

echo ""
echo "📊 Service Status:"
sudo docker compose ps

echo ""
echo "🔍 Blockscout Logs (last 20 lines):"
sudo docker logs blockscout-app --tail 20

echo ""
echo "✅ Deployment complete!"
echo ""
echo "📍 Explorer URL: http://44.198.125.22:4000"
echo "📍 Public URL:   https://explorer.unykorn.org (configure Cloudflare)"
echo ""
echo "🔧 Useful Commands:"
echo "   sudo docker compose logs -f blockscout   # Follow logs"
echo "   sudo docker compose ps                   # Check status"
echo "   sudo docker compose restart blockscout   # Restart app"
"@

$scriptPath = Join-Path $PSScriptRoot "deploy_explorer_remote.sh"
$bashScript | Out-File -FilePath $scriptPath -Encoding ASCII -NoNewline
Write-Host "✅ Script created: $scriptPath" -ForegroundColor Green

# Step 2: Upload script to server
Write-Host "`n📤 Uploading script to $ExplorerIP..." -ForegroundColor Yellow
try {
    & scp -o StrictHostKeyChecking=no -i $SSHKey $scriptPath "ubuntu@${ExplorerIP}:/tmp/deploy_explorer.sh"
    Write-Host "✅ Upload successful" -ForegroundColor Green
} catch {
    Write-Host "❌ Upload failed: $_" -ForegroundColor Red
    exit 1
}

# Step 3: Execute deployment
Write-Host "`n🚀 Executing deployment on remote server..." -ForegroundColor Yellow
Write-Host "(This will take 2-3 minutes)`n" -ForegroundColor Gray

try {
    & ssh -o StrictHostKeyChecking=no -i $SSHKey "ubuntu@${ExplorerIP}" "sudo bash /tmp/deploy_explorer.sh"
    Write-Host "`n✅ Deployment completed successfully!" -ForegroundColor Green
} catch {
    Write-Host "❌ Deployment failed: $_" -ForegroundColor Red
    exit 1
}

# Step 4: Verification
Write-Host "`n🔍 Verifying deployment..." -ForegroundColor Yellow
Start-Sleep -Seconds 10

try {
    $response = Invoke-WebRequest -Uri "http://${ExplorerIP}:4000" -Method Get -TimeoutSec 30 -UseBasicParsing
    Write-Host "✅ Explorer is responding (HTTP $($response.StatusCode))" -ForegroundColor Green
} catch {
    Write-Host "⚠️  Explorer not responding yet (may need more time to initialize)" -ForegroundColor Yellow
}

# Cleanup
Remove-Item -Path $scriptPath -Force -ErrorAction SilentlyContinue

Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan
Write-Host "🎉 Deployment Summary" -ForegroundColor Cyan
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan
Write-Host ""
Write-Host "📍 Direct Access:    http://${ExplorerIP}:4000" -ForegroundColor White
Write-Host "📍 Cloudflare URL:   https://explorer.unykorn.org (pending DNS)" -ForegroundColor White
Write-Host "🔗 RPC Endpoint:     $ValidatorRPC" -ForegroundColor White
Write-Host "⚙️  Chain ID:         1337" -ForegroundColor White
Write-Host ""
Write-Host "🔧 SSH Access:" -ForegroundColor Yellow
Write-Host "   ssh -i `"$SSHKey`" ubuntu@${ExplorerIP}" -ForegroundColor Gray
Write-Host ""
Write-Host "📊 Check Status:" -ForegroundColor Yellow
Write-Host "   ssh -i `"$SSHKey`" ubuntu@${ExplorerIP} 'cd /root/blockscout && sudo docker compose ps'" -ForegroundColor Gray
Write-Host ""
Write-Host "📜 View Logs:" -ForegroundColor Yellow
Write-Host "   ssh -i `"$SSHKey`" ubuntu@${ExplorerIP} 'sudo docker logs blockscout-app -f'" -ForegroundColor Gray
Write-Host ""
