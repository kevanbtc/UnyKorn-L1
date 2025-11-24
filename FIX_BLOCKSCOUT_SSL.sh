#!/bin/bash
# Fix Blockscout SSL issue

echo "Fixing Blockscout SSL configuration..."

cd /root/blockscout-production

# Stop services
sudo docker compose down

# Update DATABASE_URL to disable SSL
sudo sed -i 's|DATABASE_URL:.*|DATABASE_URL: postgresql://blockscout:blockscout_password_change_in_production@db:5432/blockscout?ssl=false|' docker-compose.yml

# Add SSL mode disable
if ! grep -q "ECTO_USE_SSL" docker-compose.yml; then
    sudo sed -i '/DATABASE_URL:/a\      ECTO_USE_SSL: "false"' docker-compose.yml
fi

echo "Restarting Blockscout..."
sudo docker compose up -d

echo "Waiting 30 seconds for initialization..."
sleep 30

echo "Checking status..."
sudo docker compose ps

echo "Checking backend logs..."
sudo docker logs blockscout-backend 2>&1 | tail -20

echo "Done!"
