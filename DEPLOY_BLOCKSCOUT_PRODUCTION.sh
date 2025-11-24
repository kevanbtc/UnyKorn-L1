#!/bin/bash
# ============================================================================
# DEPLOY BLOCKSCOUT - PRODUCTION EXPLORER FOR UNYKORN MAINNET
# ============================================================================
# This is the REAL explorer - looks like Etherscan/Polygonscan
# Features: Contract verification, token tracking, analytics, API
# ============================================================================

set -e

echo "═══════════════════════════════════════════════════════════"
echo "🚀 DEPLOYING BLOCKSCOUT - PROFESSIONAL BLOCK EXPLORER"
echo "═══════════════════════════════════════════════════════════"
echo ""
echo "This will replace the simple explorer with a full-featured"
echo "Blockscout instance (like Etherscan/Polygonscan)"
echo ""

# Configuration
RPC_URL="http://localhost:8545"
WS_URL="ws://localhost:8546"
CHAIN_ID="1337"
NETWORK_NAME="Unykorn Mainnet"
CURRENCY_SYMBOL="UNY"
BLOCKSCOUT_VERSION="v6.8.1"
INSTALL_DIR="/root/blockscout-production"

echo "📋 Configuration:"
echo "  Chain ID: $CHAIN_ID"
echo "  Network: $NETWORK_NAME"
echo "  RPC: $RPC_URL"
echo "  WebSocket: $WS_URL"
echo "  Currency: $CURRENCY_SYMBOL"
echo "  Version: $BLOCKSCOUT_VERSION"
echo "  Install Dir: $INSTALL_DIR"
echo ""

# Create installation directory
echo "📁 Creating installation directory..."
sudo mkdir -p "$INSTALL_DIR"
cd "$INSTALL_DIR"

# Create docker-compose.yml with FULL Blockscout stack
echo "📝 Creating docker-compose.yml..."
sudo tee docker-compose.yml > /dev/null <<'COMPOSE_EOF'
version: '3.8'

services:
  db:
    image: postgres:16-alpine
    container_name: blockscout-postgres
    restart: unless-stopped
    environment:
      POSTGRES_DB: blockscout
      POSTGRES_USER: blockscout
      POSTGRES_PASSWORD: blockscout_password_change_in_production
    volumes:
      - postgres-data:/var/lib/postgresql/data
    ports:
      - "127.0.0.1:5432:5432"
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U blockscout"]
      interval: 10s
      timeout: 5s
      retries: 5

  redis:
    image: redis:7-alpine
    container_name: blockscout-redis
    restart: unless-stopped
    volumes:
      - redis-data:/data
    command: redis-server --appendonly yes
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5

  backend:
    image: blockscout/blockscout:${DOCKER_TAG:-latest}
    container_name: blockscout-backend
    restart: unless-stopped
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy
    environment:
      # Database
      DATABASE_URL: postgresql://blockscout:blockscout_password_change_in_production@db:5432/blockscout
      
      # Ethereum Node
      ETHEREUM_JSONRPC_VARIANT: geth
      ETHEREUM_JSONRPC_HTTP_URL: http://3.226.97.70:8545
      ETHEREUM_JSONRPC_WS_URL: ws://3.226.97.70:8546
      ETHEREUM_JSONRPC_TRACE_URL: http://3.226.97.70:8545
      
      # Chain Configuration
      CHAIN_ID: "1337"
      NETWORK: Unykorn Mainnet
      SUBNETWORK: Unykorn L1
      COIN: UNY
      COIN_NAME: Unykorn
      
      # URLs
      BLOCKSCOUT_HOST: scan.unykorn.org
      BLOCKSCOUT_PROTOCOL: https
      SECRET_KEY_BASE: CHANGE_THIS_TO_RANDOM_64_CHAR_STRING_IN_PRODUCTION
      
      # Redis
      REDIS_URL: redis://redis:6379
      
      # Features
      DISABLE_WEBAPP: "false"
      DISABLE_API: "false"
      DISABLE_INDEXER: "false"
      ENABLE_SOURCIFY_INTEGRATION: "true"
      ENABLE_RUST_VERIFICATION_SERVICE: "true"
      
      # Indexing
      BLOCK_TRANSFORMER: base
      INDEXER_DISABLE_PENDING_TRANSACTIONS_FETCHER: "false"
      INDEXER_DISABLE_INTERNAL_TRANSACTIONS_FETCHER: "false"
      FIRST_BLOCK: "0"
      TRACE_FIRST_BLOCK: "0"
      
      # UI Configuration
      SUPPORTED_CHAINS: '[{"title":"Unykorn Mainnet","url":"https://scan.unykorn.org","chain_id":1337}]'
      SHOW_TESTNET_LABEL: "false"
      DISABLE_EXCHANGE_RATES: "true"
      DISABLE_KNOWN_TOKENS: "false"
      
      # API Configuration
      API_V2_ENABLED: "true"
      API_RATE_LIMIT_DISABLED: "false"
      
      # Smart Contract Verification
      VERIFICATION_MAX_LIBRARIES: "10"
      
      # Logo and Branding
      LOGO: /images/unykorn_logo.svg
      LOGO_FOOTER: /images/unykorn_logo.svg
      
    ports:
      - "4000:4000"
    volumes:
      - ./logs:/app/logs
    command: sh -c "bin/blockscout eval \"Elixir.Explorer.ReleaseTasks.create_and_migrate()\" && bin/blockscout start"

  frontend:
    image: ghcr.io/blockscout/frontend:latest
    container_name: blockscout-frontend
    restart: unless-stopped
    depends_on:
      - backend
    environment:
      NEXT_PUBLIC_API_HOST: scan.unykorn.org
      NEXT_PUBLIC_API_PROTOCOL: https
      NEXT_PUBLIC_STATS_API_HOST: https://scan.unykorn.org
      NEXT_PUBLIC_NETWORK_NAME: Unykorn Mainnet
      NEXT_PUBLIC_NETWORK_SHORT_NAME: Unykorn
      NEXT_PUBLIC_NETWORK_ID: "1337"
      NEXT_PUBLIC_NETWORK_CURRENCY_NAME: Unykorn
      NEXT_PUBLIC_NETWORK_CURRENCY_SYMBOL: UNY
      NEXT_PUBLIC_NETWORK_CURRENCY_DECIMALS: "18"
      NEXT_PUBLIC_HOMEPAGE_CHARTS: '["daily_txs","coin_price","market_cap"]'
      NEXT_PUBLIC_VISUALIZE_API_HOST: https://scan.unykorn.org
      NEXT_PUBLIC_IS_TESTNET: "false"
      NEXT_PUBLIC_API_SPEC_URL: https://scan.unykorn.org/api-docs
      NEXT_PUBLIC_HIDE_INDEXING_ALERT_BLOCKS: "true"
    ports:
      - "3000:3000"

  smart-contract-verifier:
    image: ghcr.io/blockscout/smart-contract-verifier:latest
    container_name: blockscout-verifier
    restart: unless-stopped
    environment:
      SMART_CONTRACT_VERIFIER__SERVER__HTTP__ADDR: 0.0.0.0:8043
      SMART_CONTRACT_VERIFIER__SERVER__GRPC__ADDR: 0.0.0.0:8044
    ports:
      - "8043:8043"
      - "8044:8044"

  stats:
    image: ghcr.io/blockscout/stats:latest
    container_name: blockscout-stats
    restart: unless-stopped
    depends_on:
      - backend
    environment:
      STATS__DB_URL: postgresql://blockscout:blockscout_password_change_in_production@db:5432/blockscout
      STATS__BLOCKSCOUT_DB_URL: postgresql://blockscout:blockscout_password_change_in_production@db:5432/blockscout
      STATS__CREATE_DATABASE: "true"
      STATS__RUN_MIGRATIONS: "true"
    ports:
      - "8050:8050"

volumes:
  postgres-data:
    driver: local
  redis-data:
    driver: local
COMPOSE_EOF

echo "✓ docker-compose.yml created"
echo ""

# Pull images
echo "📥 Pulling Docker images (this may take a few minutes)..."
sudo docker compose pull

# Stop old simple explorer
echo "🛑 Stopping simple explorer..."
sudo docker stop simple-explorer 2>/dev/null || true
sudo docker rm simple-explorer 2>/dev/null || true

# Start Blockscout stack
echo "🚀 Starting Blockscout..."
sudo docker compose up -d

echo ""
echo "⏳ Waiting for services to initialize (60 seconds)..."
sleep 60

# Check health
echo ""
echo "🔍 Checking service health..."
sudo docker compose ps

echo ""
echo "═══════════════════════════════════════════════════════════"
echo "✅ BLOCKSCOUT DEPLOYMENT COMPLETE"
echo "═══════════════════════════════════════════════════════════"
echo ""
echo "📊 Services Running:"
echo "  • PostgreSQL Database: localhost:5432"
echo "  • Redis Cache: localhost:6379"
echo "  • Backend API: localhost:4000"
echo "  • Frontend UI: localhost:3000"
echo "  • Smart Contract Verifier: localhost:8043"
echo "  • Stats Service: localhost:8050"
echo ""
echo "🌐 Access Points (after tunnel update):"
echo "  • Explorer UI: https://scan.unykorn.org"
echo "  • API v1: https://scan.unykorn.org/api"
echo "  • API v2: https://scan.unykorn.org/api/v2"
echo "  • GraphQL: https://scan.unykorn.org/graphql"
echo ""
echo "📝 Next Steps:"
echo "  1. Update Cloudflare tunnel to point to port 4000 (backend)"
echo "  2. Wait 5-10 minutes for full blockchain indexing"
echo "  3. Visit https://scan.unykorn.org to see professional explorer"
echo ""
echo "🔧 Management Commands:"
echo "  View logs:    sudo docker compose logs -f backend"
echo "  Restart:      sudo docker compose restart"
echo "  Stop:         sudo docker compose down"
echo "  Status:       sudo docker compose ps"
echo ""
echo "✨ Features Available:"
echo "  ✓ Block & transaction explorer"
echo "  ✓ Address pages with token balances"
echo "  ✓ Smart contract verification"
echo "  ✓ Token tracking (ERC-20/721/1155)"
echo "  ✓ Contract source code viewer"
echo "  ✓ API endpoints (REST + GraphQL)"
echo "  ✓ Analytics & charts"
echo "  ✓ Search functionality"
echo ""
echo "🎨 Professional UI - Looks like Etherscan!"
echo "═══════════════════════════════════════════════════════════"
