#!/bin/bash
# ============================================
# REAL BLOCKSCOUT DEPLOYMENT
# Production Etherscan/Polygonscan replica
# ============================================

set -e

echo "════════════════════════════════════════════════════════════════"
echo "🦄 DEPLOYING REAL BLOCKSCOUT (ETHERSCAN-STYLE)"
echo "════════════════════════════════════════════════════════════════"

# Clean slate
echo "🛑 Cleaning old installations..."
cd /root
rm -rf blockscout-deployment
mkdir -p blockscout-deployment
cd blockscout-deployment

# Stop everything
sudo docker stop $(sudo docker ps -aq --filter "name=blockscout") 2>/dev/null || true
sudo docker rm $(sudo docker ps -aq --filter "name=blockscout") 2>/dev/null || true

echo "📝 Creating production docker-compose.yml..."
cat > docker-compose.yml <<'EOF'
version: '3.8'

services:
  postgres:
    image: postgres:16-alpine
    container_name: blockscout-db
    restart: always
    command: postgres -c 'max_connections=200'
    environment:
      POSTGRES_DB: blockscout
      POSTGRES_USER: blockscout
      POSTGRES_PASSWORD: ceWb1MeLBEeOIfk65gU8EjF8
    ports:
      - "7432:5432"
    volumes:
      - postgres-data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U blockscout -d blockscout"]
      interval: 10s
      timeout: 5s
      retries: 10

  redis:
    image: redis:7-alpine
    container_name: blockscout-redis
    restart: always
    command: redis-server
    ports:
      - "7379:6379"
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5

  backend:
    image: blockscout/blockscout:6.8.0
    container_name: blockscout-backend
    restart: always
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
    command: sh -c "bin/blockscout eval \"Elixir.Explorer.ReleaseTasks.create_and_migrate()\" && bin/blockscout start"
    environment:
      ETHEREUM_JSONRPC_VARIANT: geth
      ETHEREUM_JSONRPC_HTTP_URL: http://3.226.97.70:8545
      ETHEREUM_JSONRPC_TRACE_URL: http://3.226.97.70:8545
      ETHEREUM_JSONRPC_WS_URL: ws://3.226.97.70:8546
      DATABASE_URL: postgresql://blockscout:ceWb1MeLBEeOIfk65gU8EjF8@postgres:5432/blockscout?ssl=false
      ECTO_USE_SSL: 'false'
      SECRET_KEY_BASE: RMgI4C91iOfvIY5YH1bd0xrJGSBDiJjkVNJMFGcyW4yQvmDJdvAiBVhBztPeOmZZ
      CHAIN_ID: '1337'
      PORT: '4000'
      COIN: UNY
      NETWORK: 'Unykorn Mainnet'
      SUBNETWORK: 'Unykorn L1'
      LOGO: '/images/unykorn_logo.svg'
      LOGO_FOOTER: '/images/unykorn_logo.svg'
      DISABLE_INDEXER: 'false'
      INDEXER_DISABLE_INTERNAL_TRANSACTIONS_FETCHER: 'false'
      INDEXER_DISABLE_PENDING_TRANSACTIONS_FETCHER: 'false'
      DISABLE_EXCHANGE_RATES: 'true'
      POOL_SIZE: '90'
      POOL_SIZE_API: '30'
      HEART_BEAT_TIMEOUT: '60'
      BLOCKSCOUT_HOST: 'scan.unykorn.org'
      BLOCKSCOUT_PROTOCOL: 'https'
      API_V2_ENABLED: 'true'
      REDIS_URL: redis://redis:6379
    ports:
      - "4000:4000"
    volumes:
      - backend-logs:/app/logs

  frontend:
    image: ghcr.io/blockscout/frontend:latest
    container_name: blockscout-frontend
    restart: always
    depends_on:
      - backend
    platform: linux/amd64
    environment:
      NEXT_PUBLIC_APP_HOST: 'scan.unykorn.org'
      NEXT_PUBLIC_APP_PROTOCOL: 'https'
      NEXT_PUBLIC_API_HOST: 'scan.unykorn.org'
      NEXT_PUBLIC_API_PROTOCOL: 'https'
      NEXT_PUBLIC_API_WEBSOCKET_PROTOCOL: 'wss'
      NEXT_PUBLIC_API_BASE_PATH: '/'
      NEXT_PUBLIC_NETWORK_NAME: 'Unykorn Mainnet'
      NEXT_PUBLIC_NETWORK_SHORT_NAME: 'Unykorn'
      NEXT_PUBLIC_NETWORK_ID: '1337'
      NEXT_PUBLIC_NETWORK_CURRENCY_NAME: 'Unykorn'
      NEXT_PUBLIC_NETWORK_CURRENCY_SYMBOL: 'UNY'
      NEXT_PUBLIC_NETWORK_CURRENCY_DECIMALS: '18'
      NEXT_PUBLIC_IS_TESTNET: 'false'
      NEXT_PUBLIC_API_SPEC_URL: 'https://raw.githubusercontent.com/blockscout/blockscout-api-v2-swagger/main/swagger.yaml'
      NEXT_PUBLIC_HOMEPAGE_CHARTS: '["daily_txs"]'
    ports:
      - "3000:3000"

  proxy:
    image: nginx:alpine
    container_name: blockscout-proxy
    restart: always
    depends_on:
      - backend
      - frontend
    ports:
      - "80:80"
    volumes:
      - ./nginx.conf:/etc/nginx/nginx.conf:ro

volumes:
  postgres-data:
  backend-logs:
EOF

echo "📝 Creating Nginx reverse proxy config..."
cat > nginx.conf <<'EOF'
events {
    worker_connections 1024;
}

http {
    upstream backend {
        server backend:4000;
    }

    upstream frontend {
        server frontend:3000;
    }

    server {
        listen 80;
        server_name _;

        # Frontend routes
        location / {
            proxy_pass http://frontend;
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection 'upgrade';
            proxy_set_header Host $host;
            proxy_cache_bypass $http_upgrade;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
        }

        # Backend API routes
        location /api {
            proxy_pass http://backend;
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection 'upgrade';
            proxy_set_header Host $host;
            proxy_cache_bypass $http_upgrade;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
        }

        # WebSocket endpoint
        location /socket {
            proxy_pass http://backend;
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection "upgrade";
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        }
    }
}
EOF

echo "🚀 Starting services..."
sudo docker compose pull
sudo docker compose up -d

echo "⏳ Waiting for services to initialize (60 seconds)..."
sleep 60

echo ""
echo "📊 Service Status:"
sudo docker compose ps

echo ""
echo "📋 Backend Logs:"
sudo docker logs blockscout-backend --tail 30

echo ""
echo "════════════════════════════════════════════════════════════════"
echo "✅ REAL BLOCKSCOUT DEPLOYED"
echo "════════════════════════════════════════════════════════════════"
echo ""
echo "🌐 Access URLs:"
echo "   Frontend: http://3.226.97.70:3000"
echo "   Backend API: http://3.226.97.70:4000"
echo "   Nginx Proxy: http://3.226.97.70:80"
echo "   Public: https://scan.unykorn.org"
echo ""
echo "📊 What You Get:"
echo "   ✅ Etherscan-style transaction viewer"
echo "   ✅ Block explorer with full history"
echo "   ✅ Contract verification interface"
echo "   ✅ Address pages with balances"
echo "   ✅ Token tracking"
echo "   ✅ Search by address/tx/block"
echo "   ✅ Real-time updates via WebSocket"
echo ""
echo "⏱️  Indexing will take 15-30 minutes for 19K+ blocks"
echo ""
echo "🔍 Monitor:"
echo "   sudo docker logs blockscout-backend -f"
echo "   sudo docker logs blockscout-frontend -f"
echo ""
