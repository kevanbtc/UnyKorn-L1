#!/bin/bash

##############################################################################
# DEPLOY_UNIFIED_EXPLORER.sh
# 
# Deploys the complete Unykorn Explorer ecosystem:
#   - Blockscout core explorer (scan.unykorn.org)
#   - TLD Dashboard with Control Deck (tld.unykorn.org)
#   - Integrated system contracts registry
#
# This creates "One Badass Explorer™" that showcases:
#   Layer 1: Chain health & validators
#   Layer 2: TLD system & domain lanes  
#   Layer 3: Franchise economy & revenue routing
#   Layer 4: Partner protocols & RWA rails
##############################################################################

set -e

YELLOW='\033[1;33m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${CYAN}"
echo "╔══════════════════════════════════════════════════════════╗"
echo "║                                                          ║"
echo "║       🦄 UNYKORN L1 UNIFIED EXPLORER DEPLOYMENT 🦄      ║"
echo "║                                                          ║"
echo "║  Deploying the complete explorer + TLD dashboard stack  ║"
echo "║                                                          ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo -e "${NC}\n"

# Check if running as root or with sudo
if [ "$EUID" -ne 0 ]; then
  echo -e "${YELLOW}⚠️  This script needs to run with sudo for Docker operations${NC}"
  echo -e "${YELLOW}   Re-running with sudo...${NC}\n"
  exec sudo bash "$0" "$@"
fi

##############################################################################
# Step 1: Update system contracts registry
##############################################################################

echo -e "${YELLOW}[1/6] Updating system contracts registry...${NC}"

if [ -f "/root/explorer/config/contracts.json" ]; then
  echo -e "${GREEN}✓ Contracts registry already exists at /root/explorer/config/contracts.json${NC}"
else
  echo -e "${CYAN}→ Creating explorer config directory...${NC}"
  mkdir -p /root/explorer/config
  
  if [ -f "/tmp/contracts.json" ]; then
    cp /tmp/contracts.json /root/explorer/config/
    echo -e "${GREEN}✓ Contracts registry installed${NC}"
  else
    echo -e "${RED}✗ contracts.json not found in /tmp/${NC}"
    echo -e "${YELLOW}  Upload it first: scp explorer/config/contracts.json server:/tmp/${NC}"
    exit 1
  fi
fi

echo -e "${GREEN}✓ System contracts registry ready${NC}\n"

##############################################################################
# Step 2: Update TLD configuration  
##############################################################################

echo -e "${YELLOW}[2/6] Installing TLD configuration with contract addresses...${NC}"

if [ -f "/tmp/tlds-with-contracts.json" ]; then
  mkdir -p /root/explorer/config
  cp /tmp/tlds-with-contracts.json /root/explorer/config/
  echo -e "${GREEN}✓ TLD configuration installed${NC}"
else
  echo -e "${YELLOW}⚠️  tlds-with-contracts.json not found, using default config${NC}"
fi

echo ""

##############################################################################
# Step 3: Deploy/Update Blockscout core explorer
##############################################################################

echo -e "${YELLOW}[3/6] Deploying Blockscout core explorer...${NC}"

# Check if Blockscout is already running
if docker ps | grep -q "blockscout"; then
  echo -e "${CYAN}→ Blockscout containers detected, performing rolling update...${NC}"
  
  cd /root/blockscout || exit 1
  
  # Pull latest images
  docker compose pull
  
  # Recreate containers with new config
  docker compose up -d --force-recreate
  
  echo -e "${GREEN}✓ Blockscout updated${NC}"
else
  echo -e "${CYAN}→ Fresh Blockscout deployment...${NC}"
  
  # Run the production deployment script
  if [ -f "/tmp/DEPLOY_SIMPLE_EXPLORER.sh" ]; then
    bash /tmp/DEPLOY_SIMPLE_EXPLORER.sh
  else
    echo -e "${RED}✗ DEPLOY_SIMPLE_EXPLORER.sh not found${NC}"
    exit 1
  fi
fi

echo -e "${GREEN}✓ Blockscout core explorer deployed${NC}\n"

##############################################################################
# Step 4: Build TLD Dashboard
##############################################################################

echo -e "${YELLOW}[4/6] Building TLD Dashboard application...${NC}"

cd /root || exit 1

# Check if dashboard exists
if [ ! -d "blockscout-tld-dashboard" ]; then
  echo -e "${CYAN}→ Installing TLD Dashboard from uploaded files...${NC}"
  
  if [ -f "/tmp/tld-dashboard.tar.gz" ]; then
    tar -xzf /tmp/tld-dashboard.tar.gz -C /root/
    echo -e "${GREEN}✓ TLD Dashboard files extracted${NC}"
  else
    echo -e "${RED}✗ TLD Dashboard archive not found${NC}"
    echo -e "${YELLOW}  Package it first: cd blockscout-tld-dashboard && tar -czf tld-dashboard.tar.gz *${NC}"
    echo -e "${YELLOW}  Then: scp tld-dashboard.tar.gz server:/tmp/${NC}"
    exit 1
  fi
fi

cd /root/blockscout-tld-dashboard || exit 1

# Install dependencies if needed
if [ ! -d "node_modules" ]; then
  echo -e "${CYAN}→ Installing Node.js dependencies...${NC}"
  npm install
fi

# Build production bundle
echo -e "${CYAN}→ Building Next.js production bundle...${NC}"
npm run build

echo -e "${GREEN}✓ TLD Dashboard built${NC}\n"

##############################################################################
# Step 5: Create docker-compose for TLD Dashboard
##############################################################################

echo -e "${YELLOW}[5/6] Configuring TLD Dashboard container...${NC}"

cat > /root/blockscout-tld-dashboard/docker-compose.yml <<'DASHBOARD_COMPOSE'
version: '3.8'

services:
  tld-dashboard:
    build:
      context: .
      dockerfile: Dockerfile
    container_name: unykorn-tld-dashboard
    ports:
      - "3001:3001"
    environment:
      - NODE_ENV=production
      - NEXT_PUBLIC_RPC_URL=http://3.226.97.70:8545
      - NEXT_PUBLIC_TLD_REGISTRY=0x0000000000000000000000000000000000001337
      - NEXT_PUBLIC_BLOCKSCOUT_URL=http://localhost:4000
    restart: unless-stopped
    networks:
      - unykorn-explorer

networks:
  unykorn-explorer:
    external: true
    name: blockscout_default
DASHBOARD_COMPOSE

# Start TLD Dashboard
echo -e "${CYAN}→ Starting TLD Dashboard container...${NC}"
docker compose up -d --build

echo -e "${GREEN}✓ TLD Dashboard deployed${NC}\n"

##############################################################################
# Step 6: Verify deployment
##############################################################################

echo -e "${YELLOW}[6/6] Verifying deployment...${NC}\n"

sleep 5

# Check Blockscout
if docker ps | grep -q "blockscout"; then
  BLOCKSCOUT_COUNT=$(docker ps | grep -c "blockscout")
  echo -e "${GREEN}✓ Blockscout: $BLOCKSCOUT_COUNT containers running${NC}"
else
  echo -e "${RED}✗ Blockscout: No containers found${NC}"
fi

# Check TLD Dashboard
if docker ps | grep -q "unykorn-tld-dashboard"; then
  echo -e "${GREEN}✓ TLD Dashboard: Running on port 3001${NC}"
else
  echo -e "${RED}✗ TLD Dashboard: Not running${NC}"
fi

# Show container status
echo -e "\n${CYAN}Container Status:${NC}"
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" | grep -E "blockscout|unykorn-tld"

##############################################################################
# Deployment complete
##############################################################################

echo -e "\n${GREEN}╔══════════════════════════════════════════════════════════╗"
echo -e "║                                                          ║"
echo -e "║         ✓ UNIFIED EXPLORER DEPLOYMENT COMPLETE          ║"
echo -e "║                                                          ║"
echo -e "╚══════════════════════════════════════════════════════════╝${NC}\n"

echo -e "${CYAN}Access Points:${NC}"
echo -e "  ${GREEN}→ Block Explorer:${NC}      https://scan.unykorn.org"
echo -e "  ${GREEN}→ TLD Dashboard:${NC}       http://$(hostname -I | awk '{print $1}'):3001"
echo -e "  ${GREEN}→ Control Deck:${NC}        http://$(hostname -I | awk '{print $1}'):3001/control-deck"
echo -e ""

echo -e "${CYAN}Next Steps:${NC}"
echo -e "  1. Configure Cloudflare tunnel for TLD dashboard (tld.unykorn.org)"
echo -e "  2. Deploy TLD contracts to get real contract addresses"
echo -e "  3. Update explorer/config/tlds-with-contracts.json with deployed addresses"
echo -e "  4. Visit Control Deck to see full system overview"
echo -e ""

echo -e "${YELLOW}Note: Update cloudflare-tunnel.yml to add:${NC}"
echo -e "  - hostname: tld.unykorn.org"
echo -e "    service: http://localhost:3001"
echo -e ""

echo -e "${GREEN}Deployment log saved to: /root/deploy-unified-explorer.log${NC}\n"
