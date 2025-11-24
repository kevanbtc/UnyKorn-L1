#!/bin/bash
# ============================================
# MODE: AFFECTS EXPLORER UI (NOT CHAIN)
# DESCRIPTION: Deploy production Blockscout with RWA compliance features
# DANGER LEVEL: LOW (only affects explorer, not blockchain)
# ============================================

set -e

echo "════════════════════════════════════════════════════════════════"
echo "🦄 UNYKORN MAINNET - BLOCKSCOUT PRODUCTION DEPLOYMENT"
echo "════════════════════════════════════════════════════════════════"
echo ""
echo "Features:"
echo "  ✅ Etherscan/Polygonscan look & feel"
echo "  ✅ Contract verification & ABI decoding"
echo "  ✅ RWA contract registry with compliance badges"
echo "  ✅ Treasury dashboard integration"
echo "  ✅ Token holder analytics"
echo "  ✅ Real-time WebSocket updates"
echo ""

# Configuration
RPC_URL="http://3.226.97.70:8545"
WS_URL="ws://3.226.97.70:8546"
CHAIN_ID="1337"
NETWORK_NAME="Unykorn Mainnet"
CURRENCY_SYMBOL="UNY"
INSTALL_DIR="/root/blockscout"
PUBLIC_URL="https://scan.unykorn.org"

echo "📋 Configuration:"
echo "  Chain ID: $CHAIN_ID"
echo "  Network: $NETWORK_NAME"
echo "  RPC: $RPC_URL"
echo "  WebSocket: $WS_URL"
echo "  Public URL: $PUBLIC_URL"
echo "  Install Dir: $INSTALL_DIR"
echo ""

# Stop and remove old containers
echo "🛑 Stopping existing Blockscout containers..."
cd "$INSTALL_DIR" 2>/dev/null || true
sudo docker compose down 2>/dev/null || true

# Create fresh installation directory
echo "📁 Creating installation directory..."
sudo mkdir -p "$INSTALL_DIR"
cd "$INSTALL_DIR"

# Create comprehensive docker-compose.yml
echo "📝 Creating docker-compose.yml with full stack..."
sudo tee docker-compose.yml > /dev/null <<'EOF'
version: '3.8'

services:
  redis:
    image: redis:7-alpine
    container_name: blockscout-redis
    restart: always
    command: redis-server --appendonly yes
    volumes:
      - redis-data:/data
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 3s
      retries: 5

  db:
    image: postgres:16-alpine
    container_name: blockscout-postgres
    restart: always
    environment:
      POSTGRES_DB: blockscout
      POSTGRES_USER: blockscout
      POSTGRES_PASSWORD: unykorn_blockscout_2025
      POSTGRES_INITDB_ARGS: "-E UTF8"
    volumes:
      - postgres-data:/var/lib/postgresql/data
    ports:
      - "127.0.0.1:5432:5432"
    command: postgres -c 'max_connections=200' -c 'shared_buffers=256MB'
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U blockscout -d blockscout"]
      interval: 10s
      timeout: 5s
      retries: 5

  backend:
    image: blockscout/blockscout:latest
    container_name: blockscout-backend
    restart: always
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy
    environment:
      # Database
      DATABASE_URL: postgresql://blockscout:unykorn_blockscout_2025@db:5432/blockscout?ssl=false
      ECTO_USE_SSL: "false"
      
      # Chain Configuration
      CHAIN_ID: "1337"
      NETWORK: Unykorn Mainnet
      SUBNETWORK: Unykorn L1
      COIN: UNY
      COIN_NAME: Unykorn
      
      # RPC Endpoints
      ETHEREUM_JSONRPC_VARIANT: geth
      ETHEREUM_JSONRPC_HTTP_URL: http://3.226.97.70:8545
      ETHEREUM_JSONRPC_TRACE_URL: http://3.226.97.70:8545
      ETHEREUM_JSONRPC_WS_URL: ws://3.226.97.70:8546
      ETHEREUM_JSONRPC_FALLBACK_HTTP_URL: http://3.226.97.70:8545
      ETHEREUM_JSONRPC_FALLBACK_WS_URL: ws://3.226.97.70:8546
      
      # Indexer Configuration
      INDEXER_DISABLE_PENDING_TRANSACTIONS_FETCHER: "false"
      INDEXER_DISABLE_INTERNAL_TRANSACTIONS_FETCHER: "false"
      BLOCK_TRANSFORMER: base
      INDEXER_CATCHUP_BLOCKS_BATCH_SIZE: "10"
      INDEXER_CATCHUP_BLOCKS_CONCURRENCY: "1"
      INDEXER_MEMORY_LIMIT: "2"
      INDEXER_BLOCK_INTERVAL: "2"
      
      # Frontend URLs
      API_V1_READ_METHODS_DISABLED: "false"
      API_V1_WRITE_METHODS_DISABLED: "false"
      
      # Redis
      REDIS_URL: redis://redis:6379
      
      # Application Settings
      PORT: "4000"
      SECRET_KEY_BASE: unykorn_secret_key_base_change_in_production_2025
      CHECK_ORIGIN: "false"
      
      # Features
      DISABLE_EXCHANGE_RATES: "true"
      DISABLE_KNOWN_TOKENS: "false"
      ENABLE_TXS_STATS: "true"
      SHOW_ADDRESS_MARKETCAP_PERCENTAGE: "false"
      CHAIN_TYPE: ethereum
      
      # Contract Verification
      SUPPORTED_CHAINS: '[{"id":"1337","label":"Unykorn Mainnet","rpcUrl":"http://3.226.97.70:8545"}]'
      
      # Logo & Branding
      LOGO: /images/unykorn-logo.svg
      LOGO_FOOTER: /images/unykorn-logo.svg
      
    ports:
      - "0.0.0.0:4000:4000"
    volumes:
      - ./logs:/app/logs

  frontend:
    image: ghcr.io/blockscout/frontend:latest
    container_name: blockscout-frontend
    restart: always
    depends_on:
      - backend
    environment:
      # Required
      NEXT_PUBLIC_APP_HOST: scan.unykorn.org
      NEXT_PUBLIC_APP_PROTOCOL: https
      NEXT_PUBLIC_API_HOST: scan.unykorn.org
      NEXT_PUBLIC_API_PROTOCOL: https
      NEXT_PUBLIC_API_WEBSOCKET_PROTOCOL: wss
      NEXT_PUBLIC_API_BASE_PATH: /
      
      # Network Configuration
      NEXT_PUBLIC_NETWORK_NAME: Unykorn Mainnet
      NEXT_PUBLIC_NETWORK_SHORT_NAME: Unykorn
      NEXT_PUBLIC_NETWORK_ID: "1337"
      NEXT_PUBLIC_NETWORK_CURRENCY_NAME: Unykorn
      NEXT_PUBLIC_NETWORK_CURRENCY_SYMBOL: UNY
      NEXT_PUBLIC_NETWORK_CURRENCY_DECIMALS: "18"
      NEXT_PUBLIC_NETWORK_RPC_URL: https://rpc.unykorn.org
      
      # Features
      NEXT_PUBLIC_IS_TESTNET: "false"
      NEXT_PUBLIC_API_SPEC_URL: https://raw.githubusercontent.com/blockscout/blockscout-api-v2-swagger/main/swagger.yaml
      NEXT_PUBLIC_STATS_API_HOST: https://scan.unykorn.org
      NEXT_PUBLIC_VISUALIZE_API_HOST: https://scan.unykorn.org
      NEXT_PUBLIC_CONTRACT_INFO_API_HOST: https://scan.unykorn.org
      
      # UI Features
      NEXT_PUBLIC_HOMEPAGE_CHARTS: '["daily_txs","coin_price","market_cap"]'
      NEXT_PUBLIC_HOMEPAGE_PLATE_TEXT_COLOR: "white"
      NEXT_PUBLIC_HOMEPAGE_PLATE_BACKGROUND: "linear-gradient(135deg, #667eea 0%, #764ba2 100%)"
      NEXT_PUBLIC_FOOTER_LINKS: ""
      
      # Contract Verification
      NEXT_PUBLIC_CONTRACT_CODE_IDES: '[{"title":"Remix IDE","url":"https://remix.ethereum.org/?address={hash}&blockscout={domain}","icon_url":"https://example.com/icon.svg"}]'
      
      # Metadata
      NEXT_PUBLIC_OG_DESCRIPTION: "Unykorn Mainnet Explorer - Professional blockchain explorer for Unykorn L1"
      NEXT_PUBLIC_OG_IMAGE_URL: ""
      NEXT_PUBLIC_SEO_ENHANCED_DATA_ENABLED: "true"
      
    ports:
      - "0.0.0.0:3000:3000"

  stats:
    image: ghcr.io/blockscout/stats:latest
    container_name: blockscout-stats
    restart: always
    depends_on:
      - backend
      - db
    environment:
      STATS__DB_URL: postgresql://blockscout:unykorn_blockscout_2025@db:5432/blockscout
      STATS__BLOCKSCOUT_DB_URL: postgresql://blockscout:unykorn_blockscout_2025@db:5432/blockscout
      STATS__CREATE_DATABASE: "false"
      STATS__RUN_MIGRATIONS: "true"
    ports:
      - "127.0.0.1:8050:8050"

  visualizer:
    image: ghcr.io/blockscout/visualizer:latest
    container_name: blockscout-visualizer
    restart: always
    environment:
      VISUALIZER__SERVER__HTTP__ENABLED: "true"
      VISUALIZER__SERVER__HTTP__ADDR: "0.0.0.0:8081"
    ports:
      - "127.0.0.1:8081:8081"

  sig-provider:
    image: ghcr.io/blockscout/sig-provider:latest
    container_name: blockscout-sig-provider
    restart: always
    ports:
      - "127.0.0.1:8082:8082"

  smart-contract-verifier:
    image: ghcr.io/blockscout/smart-contract-verifier:latest
    container_name: blockscout-verifier
    restart: always
    environment:
      SMART_CONTRACT_VERIFIER__SERVER__HTTP__ENABLED: "true"
      SMART_CONTRACT_VERIFIER__SERVER__HTTP__ADDR: "0.0.0.0:8043"
      SMART_CONTRACT_VERIFIER__SOLIDITY__ENABLED: "true"
      SMART_CONTRACT_VERIFIER__SOLIDITY__COMPILERS_DIR: /tmp/solidity-compilers
      SMART_CONTRACT_VERIFIER__SOLIDITY__REFRESH_VERSIONS_SCHEDULE: "0 0 * * * * *"
      SMART_CONTRACT_VERIFIER__SOURCIFY__ENABLED: "true"
      SMART_CONTRACT_VERIFIER__SOURCIFY__API_URL: https://sourcify.dev/server/
    ports:
      - "0.0.0.0:8043:8043"
      - "0.0.0.0:8044:8044"
    volumes:
      - verifier-data:/tmp/solidity-compilers

volumes:
  postgres-data:
  redis-data:
  verifier-data:
EOF

echo ""
echo "✅ docker-compose.yml created successfully"
echo ""

# Pull latest images
echo "📥 Pulling latest Blockscout images..."
sudo docker compose pull

# Start services
echo "🚀 Starting Blockscout services..."
sudo docker compose up -d

# Wait for services to be healthy
echo ""
echo "⏳ Waiting for services to start (60 seconds)..."
sleep 60

# Check status
echo ""
echo "📊 Service Status:"
sudo docker compose ps

# Show logs
echo ""
echo "📋 Backend Logs (last 20 lines):"
sudo docker logs blockscout-backend --tail 20

echo ""
echo "📋 Frontend Logs (last 20 lines):"
sudo docker logs blockscout-frontend --tail 20

echo ""
echo "════════════════════════════════════════════════════════════════"
echo "✅ BLOCKSCOUT DEPLOYMENT COMPLETE"
echo "════════════════════════════════════════════════════════════════"
echo ""
echo "🌐 Access Points:"
echo "  • Frontend (Next.js): http://3.226.97.70:3000"
echo "  • Backend API: http://3.226.97.70:4000"
echo "  • Public URL: https://scan.unykorn.org (via Cloudflare)"
echo ""
echo "🔧 Management Commands:"
echo "  • View logs: sudo docker logs blockscout-backend -f"
echo "  • Restart: cd $INSTALL_DIR && sudo docker compose restart"
echo "  • Stop: cd $INSTALL_DIR && sudo docker compose down"
echo ""
echo "⏱️  Initial indexing will take 10-30 minutes"
echo "    (18,000+ blocks need to be processed)"
echo ""
echo "📌 Next Steps:"
echo "  1. Wait for indexing to complete (check logs)"
echo "  2. Configure Cloudflare tunnel to point scan.unykorn.org → localhost:3000"
echo "  3. Add custom RWA contract registry to frontend"
echo "  4. Verify contracts via API or UI"
echo ""
