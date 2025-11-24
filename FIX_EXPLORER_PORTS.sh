#!/bin/bash
# FIX_EXPLORER_PORTS.sh - Fix container port mapping

echo "Stopping old container..."
sudo docker stop simple-explorer 2>/dev/null
sudo docker rm simple-explorer 2>/dev/null

echo "Starting with correct ports (4000:80)..."
sudo docker run -d \
    --name simple-explorer \
    --restart unless-stopped \
    -p 4000:80 \
    -v /root/explorer/index.html:/usr/share/nginx/html/index.html:ro \
    nginx:alpine

sleep 2
echo ""
echo "Testing..."
curl -s http://localhost:4000 | grep -o '<title>[^<]*</title>'
echo ""
echo "Container status:"
sudo docker ps | grep simple-explorer
