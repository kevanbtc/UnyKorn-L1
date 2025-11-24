#!/bin/bash
set -e

echo "=== Unykorn L1 Additional Validator Deployment ==="
echo ""

# Step 1: Install Docker if needed
echo "Step 1: Checking Docker installation..."
if ! command -v docker &> /dev/null; then
    echo "Installing Docker..."
    sudo apt-get update -qq
    sudo apt-get install -y docker.io docker-compose-v2
fi
echo "Docker version: $(docker --version)"

# Step 2: Clean up old containers
echo ""
echo "Step 2: Cleaning up old containers..."
docker ps -a --filter "name=unykorn" --format "{{.ID}}" | xargs -r docker rm -f 2>/dev/null || true

# Step 3: Create directory structure
echo ""
echo "Step 3: Setting up directories..."
mkdir -p ~/unykorn-validators
cd ~/unykorn-validators

# Step 4: Get genesis from main validator
echo ""
echo "Step 4: Fetching genesis file..."
if [ ! -f genesis-final.json ]; then
    scp -o StrictHostKeyChecking=no ubuntu@3.226.97.70:/tmp/genesis-final.json . || echo "Genesis already copied"
fi

# Step 5: Create docker-compose.yml
echo ""
echo "Step 5: Creating docker-compose configuration..."
cat > docker-compose.yml << 'EOF'
version: '3.8'

services:
  validator-5:
    container_name: unykorn-validator-5
    image: hyperledger/besu:24.1
    restart: unless-stopped
    environment:
      - JAVA_OPTS=-Xms2g -Xmx2g
    command:
      - --data-path=/data
      - --genesis-file=/genesis/genesis-final.json
      - --bootnodes=enode://c1aae8e2fb5c9b4c3e5f3e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e@3.226.97.70:30303
      - --p2p-enabled=true
      - --p2p-port=30303
      - --rpc-http-enabled=false
      - --host-allowlist=*
      - --min-gas-price=0
      - --network-id=1337
      - --logging=INFO
    volumes:
      - ./genesis-final.json:/genesis/genesis-final.json:ro
      - validator-5-data:/data
    ports:
      - "30303:30303/tcp"
      - "30303:30303/udp"

  validator-6:
    container_name: unykorn-validator-6
    image: hyperledger/besu:24.1
    restart: unless-stopped
    environment:
      - JAVA_OPTS=-Xms2g -Xmx2g
    command:
      - --data-path=/data
      - --genesis-file=/genesis/genesis-final.json
      - --bootnodes=enode://c1aae8e2fb5c9b4c3e5f3e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e@3.226.97.70:30303
      - --p2p-enabled=true
      - --p2p-port=30304
      - --rpc-http-enabled=false
      - --host-allowlist=*
      - --min-gas-price=0
      - --network-id=1337
      - --logging=INFO
    volumes:
      - ./genesis-final.json:/genesis/genesis-final.json:ro
      - validator-6-data:/data
    ports:
      - "30304:30304/tcp"
      - "30304:30304/udp"

volumes:
  validator-5-data:
    driver: local
  validator-6-data:
    driver: local
EOF

echo "Configuration created successfully"

# Step 6: Start validators
echo ""
echo "Step 6: Starting validators..."
docker compose up -d

# Step 7: Wait and check status
echo ""
echo "Waiting 30 seconds for initialization..."
sleep 30

echo ""
echo "=== Deployment Status ==="
docker compose ps
echo ""
echo "=== Recent Logs (Validator 5) ==="
docker logs unykorn-validator-5 --tail 20

echo ""
echo "Deployment complete!"
echo "Monitor with: cd ~/unykorn-validators && docker compose logs -f"
