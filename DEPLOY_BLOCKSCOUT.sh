#!/bin/bash
# DEPLOY_BLOCKSCOUT.sh
# Deploy Blockscout Explorer on AWS Validator
# Run on: ubuntu@3.226.97.70

set -e

echo "============================================================"
echo "   DEPLOYING BLOCKSCOUT EXPLORER"
echo "   Target: http://3.226.97.70:4000 -> https://scan.unykorn.org"
echo "============================================================"

# Install Docker if not present
if ! command -v docker &> /dev/null; then
    echo "[STEP 1] Installing Docker..."
    sudo apt update
    sudo apt install -y docker.io docker-compose
    sudo usermod -aG docker ubuntu
    echo "[OK] Docker installed"
else
    echo "[OK] Docker already installed"
fi

# Create blockscout directory
echo ""
echo "[STEP 2] Creating blockscout directory..."
sudo mkdir -p /root/blockscout
cd /root/blockscout

# Create docker-compose.yml
echo ""
echo "[STEP 3] Generating docker-compose.yml..."
sudo tee docker-compose.yml > /dev/null << 'EOF'

services:
  db:
    image: postgres:14
    container_name: blockscout-postgres
    environment:
      POSTGRES_USER: blockscout
      POSTGRES_PASSWORD: blockscout_secure_pass_1337
      POSTGRES_DB: blockscout
    volumes:
      - postgres-data:/var/lib/postgresql/data
    restart: unless-stopped
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U blockscout"]
      interval: 10s
      timeout: 5s
      retries: 5

  redis:
    image: redis:7-alpine
    container_name: blockscout-redis
    command: redis-server --appendonly yes
    volumes:
      - redis-data:/data
    restart: unless-stopped

  blockscout:
    image: blockscout/blockscout:latest
    container_name: blockscout-app
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_started
    environment:
      # Security
      SECRET_KEY_BASE: "UNYKORN1337BLOCKSCOUT_SECRET_KEY_BASE_CHANGE_IN_PRODUCTION_1234567890ABCDEF"
      
      # Database
      DATABASE_URL: postgresql://blockscout:blockscout_secure_pass_1337@db:5432/blockscout?ssl=false
      
      # RPC Endpoints
      ETHEREUM_JSONRPC_HTTP_URL: http://3.226.97.70:8545
      ETHEREUM_JSONRPC_TRACE_URL: http://3.226.97.70:8545
      ETHEREUM_JSONRPC_WS_URL: ws://3.226.97.70:8546
      
      # Network Config
      NETWORK: Unykorn Mainnet
      SUBNETWORK: Chain ID 1337
      CHAIN_ID: "1337"
      ETHEREUM_JSONRPC_VARIANT: besu
      COIN: UNY
      COIN_NAME: Unykorn
      
      # Server Config
      PORT: "4000"
      ECTO_USE_SSL: "false"
      
      # Redis
      REDIS_URL: redis://redis:6379
      
      # UI Config
      LOGO: /images/blockscout_logo.svg
      LOGO_FOOTER: /images/blockscout_logo.svg
      SHOW_PRICE_CHART: "false"
      SHOW_TXS_CHART: "true"
      APPS_MENU: "true"
      EXTERNAL_APPS: "[]"
      
      # Indexer Config
      INDEXER_DISABLE_PENDING_TRANSACTIONS_FETCHER: "false"
      INDEXER_DISABLE_INTERNAL_TRANSACTIONS_FETCHER: "false"
      BLOCK_TRANSFORMER: base
      GRAPHIQL_TRANSACTION: "0x0000000000000000000000000000000000000000000000000000000000000000"
      
      # API Config
      API_V2_ENABLED: "true"
      
      # Feature Flags
      ENABLE_SOURCIFY_INTEGRATION: "false"
      ENABLE_TXS_STATS: "true"
      
    ports:
      - "4000:4000"
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "wget", "-q", "--spider", "http://localhost:4000"]
      interval: 30s
      timeout: 10s
      retries: 3

volumes:
  postgres-data:
  redis-data:
EOF

echo "[OK] docker-compose.yml created"

# Start services
echo ""
echo "[STEP 4] Starting Blockscout services..."
sudo docker compose down 2>/dev/null || true
sudo docker compose pull
sudo docker compose up -d

echo ""
echo "[STEP 5] Waiting for services to initialize (30s)..."
sleep 30

# Check status
echo ""
echo "[STEP 6] Checking service health..."
sudo docker compose ps

echo ""
echo "============================================================"
echo "   BLOCKSCOUT DEPLOYMENT COMPLETE"
echo "============================================================"
echo ""
echo "Local URL:  http://3.226.97.70:4000"
echo "Public URL: https://scan.unykorn.org (via Cloudflare tunnel)"
echo ""
echo "Check logs: cd /root/blockscout && docker compose logs -f blockscout"
echo "Restart:    cd /root/blockscout && docker compose restart blockscout"
echo "Stop:       cd /root/blockscout && docker compose down"
echo ""
echo "Blockscout will index from block 0. Initial sync: ~5-10 minutes."
echo "============================================================"
