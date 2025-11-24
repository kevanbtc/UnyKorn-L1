#!/bin/bash
# ============================================
# UNYKORN VALIDATOR #2 - AWS DEPLOYMENT
# ============================================
# This script deploys a new QBFT validator on AWS EC2
# Automatically generates keys, configures Besu, and joins the network

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

echo -e "${CYAN}╔══════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║          UNYKORN VALIDATOR #2 - AWS DEPLOYMENT                   ║${NC}"
echo -e "${CYAN}║                  Chain ID: 1337                                  ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════════════════════╝${NC}"

# Prerequisites check
echo -e "\n${YELLOW}[STEP 1/8] Checking prerequisites...${NC}"

if ! command -v docker &> /dev/null; then
    echo -e "${RED}Docker not found. Installing...${NC}"
    curl -fsSL https://get.docker.com -o get-docker.sh
    sudo sh get-docker.sh
    sudo usermod -aG docker $USER
    echo -e "${GREEN}✓ Docker installed${NC}"
else
    echo -e "${GREEN}✓ Docker found${NC}"
fi

if ! command -v docker-compose &> /dev/null; then
    echo -e "${RED}Docker Compose not found. Installing...${NC}"
    sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    sudo chmod +x /usr/local/bin/docker-compose
    echo -e "${GREEN}✓ Docker Compose installed${NC}"
else
    echo -e "${GREEN}✓ Docker Compose found${NC}"
fi

# Create directory structure
echo -e "\n${YELLOW}[STEP 2/8] Creating directory structure...${NC}"
sudo mkdir -p /opt/unykorn/validator2/{data,keys,config}
cd /opt/unykorn/validator2

# Generate validator key
echo -e "\n${YELLOW}[STEP 3/8] Generating validator key...${NC}"
docker run --rm -v /opt/unykorn/validator2/keys:/keys hyperledger/besu:latest \
    operator generate-blockchain-config --config-file=/keys/qbftConfigFile.json \
    --to=/keys --private-key-file-name=validator2

VALIDATOR2_KEY=$(cat /opt/unykorn/validator2/keys/keys/validator2.pub)
VALIDATOR2_ADDRESS=$(echo $VALIDATOR2_KEY | sed 's/0x//' | tail -c 41)

echo -e "${GREEN}✓ Validator key generated${NC}"
echo -e "${CYAN}Public Key: ${VALIDATOR2_KEY}${NC}"
echo -e "${CYAN}Address: 0x${VALIDATOR2_ADDRESS}${NC}"

# Get genesis from Validator #1
echo -e "\n${YELLOW}[STEP 4/8] Fetching genesis from mainnet...${NC}"
curl -X POST -H "Content-Type: application/json" \
    --data '{"jsonrpc":"2.0","method":"eth_getBlockByNumber","params":["0x0", false],"id":1}' \
    http://3.226.97.70:8545 | jq -r '.result' > /tmp/genesis_block.json

# Download genesis template
echo -e "${GREEN}✓ Genesis block retrieved${NC}"

# Create genesis.json with validator #2 added
cat > /opt/unykorn/validator2/config/genesis.json <<EOF
{
  "config": {
    "chainId": 1337,
    "homesteadBlock": 0,
    "eip150Block": 0,
    "eip155Block": 0,
    "eip158Block": 0,
    "byzantiumBlock": 0,
    "constantinopleBlock": 0,
    "petersburgBlock": 0,
    "istanbulBlock": 0,
    "berlinBlock": 0,
    "londonBlock": 0,
    "qbft": {
      "blockperiodseconds": 2,
      "epochlength": 30000,
      "requesttimeoutseconds": 4
    }
  },
  "nonce": "0x0",
  "timestamp": "0x0",
  "extraData": "0x0000000000000000000000000000000000000000000000000000000000000000e3d8fc8cd90dc851f49af7808a85703988f83641${VALIDATOR2_ADDRESS}0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000",
  "gasLimit": "0x1c9c380",
  "difficulty": "0x1",
  "mixHash": "0x63746963616c2062797a616e74696e65206661756c7420746f6c6572616e6365",
  "coinbase": "0x0000000000000000000000000000000000000000",
  "alloc": {}
}
EOF

echo -e "${GREEN}✓ Genesis configured with validator #2${NC}"

# Get validator #1 enode
echo -e "\n${YELLOW}[STEP 5/8] Retrieving validator #1 enode...${NC}"
VALIDATOR1_ENODE=$(curl -s -X POST -H "Content-Type: application/json" \
    --data '{"jsonrpc":"2.0","method":"admin_nodeInfo","params":[],"id":1}' \
    http://3.226.97.70:8545 | jq -r '.result.enode')

echo -e "${GREEN}✓ Validator #1 enode: ${VALIDATOR1_ENODE}${NC}"

# Create static-nodes.json
cat > /opt/unykorn/validator2/config/static-nodes.json <<EOF
[
  "${VALIDATOR1_ENODE}"
]
EOF

# Create Docker Compose file
echo -e "\n${YELLOW}[STEP 6/8] Creating Docker Compose configuration...${NC}"
cat > /opt/unykorn/validator2/docker-compose.yml <<'EOFCOMPOSE'
version: '3.8'

services:
  validator2:
    image: hyperledger/besu:latest
    container_name: unykorn-validator-2
    restart: unless-stopped
    ports:
      - "8547:8545"  # RPC (non-overlapping with validator 1)
      - "8548:8546"  # WebSocket
      - "30304:30303" # P2P
      - "9546:9545"  # Metrics
    volumes:
      - ./data:/var/lib/besu
      - ./config/genesis.json:/config/genesis.json:ro
      - ./config/static-nodes.json:/config/static-nodes.json:ro
      - ./keys/keys/validator2.key:/config/key:ro
    command:
      - --genesis-file=/config/genesis.json
      - --data-path=/var/lib/besu
      - --node-private-key-file=/config/key
      - --rpc-http-enabled=true
      - --rpc-http-host=0.0.0.0
      - --rpc-http-port=8545
      - --rpc-http-cors-origins=*
      - --rpc-http-api=ETH,NET,WEB3,ADMIN,DEBUG,TRACE,TXPOOL,QBFT
      - --rpc-ws-enabled=true
      - --rpc-ws-host=0.0.0.0
      - --rpc-ws-port=8546
      - --rpc-ws-api=ETH,NET,WEB3,ADMIN,DEBUG,TRACE,TXPOOL,QBFT
      - --host-allowlist=*
      - --p2p-enabled=true
      - --p2p-host=0.0.0.0
      - --p2p-port=30303
      - --discovery-enabled=false
      - --static-nodes-file=/config/static-nodes.json
      - --metrics-enabled=true
      - --metrics-host=0.0.0.0
      - --metrics-port=9545
      - --min-gas-price=0
      - --tx-pool-retention-hours=999
      - --network-id=1337
    networks:
      - unykorn-network
    healthcheck:
      test: ["CMD", "wget", "--spider", "-q", "http://localhost:8545"]
      interval: 10s
      timeout: 5s
      retries: 3

networks:
  unykorn-network:
    driver: bridge
EOFCOMPOSE

echo -e "${GREEN}✓ Docker Compose file created${NC}"

# Set permissions
echo -e "\n${YELLOW}[STEP 7/8] Setting permissions...${NC}"
sudo chmod 600 /opt/unykorn/validator2/keys/keys/validator2.key
sudo chown -R $USER:$USER /opt/unykorn/validator2

# Start validator
echo -e "\n${YELLOW}[STEP 8/8] Starting validator #2...${NC}"
cd /opt/unykorn/validator2
docker-compose up -d

echo -e "${GREEN}✓ Validator #2 started${NC}"

# Wait for startup
echo -e "\n${YELLOW}Waiting 15 seconds for validator to initialize...${NC}"
sleep 15

# Verify
echo -e "\n${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${CYAN}VALIDATOR #2 STATUS${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"

BLOCK=$(curl -s -X POST -H "Content-Type: application/json" \
    --data '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' \
    http://localhost:8547 | jq -r '.result')

PEERS=$(curl -s -X POST -H "Content-Type: application/json" \
    --data '{"jsonrpc":"2.0","method":"net_peerCount","params":[],"id":1}' \
    http://localhost:8547 | jq -r '.result')

SYNCING=$(curl -s -X POST -H "Content-Type: application/json" \
    --data '{"jsonrpc":"2.0","method":"eth_syncing","params":[],"id":1}' \
    http://localhost:8547 | jq -r '.result')

echo -e "${GREEN}✓ RPC Port: 8547${NC}"
echo -e "${GREEN}✓ Current Block: $((16#${BLOCK#0x}))${NC}"
echo -e "${GREEN}✓ Peer Count: $((16#${PEERS#0x}))${NC}"
echo -e "${GREEN}✓ Syncing: ${SYNCING}${NC}"

echo -e "\n${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}DEPLOYMENT COMPLETE${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"

echo -e "\n${YELLOW}NEXT STEPS:${NC}"
echo -e "1. Add validator #2 address to mainnet via QBFT propose API"
echo -e "2. Regenerate genesis with both validators in extraData"
echo -e "3. Deploy validators #3 and #4"
echo -e "4. Update static-nodes.json on all validators"
echo -e "\n${CYAN}Validator #2 Address: 0x${VALIDATOR2_ADDRESS}${NC}"
echo -e "${CYAN}Validator #2 Public Key: ${VALIDATOR2_KEY}${NC}"
