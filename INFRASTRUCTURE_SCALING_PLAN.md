# Unykorn L1 Infrastructure Scaling Plan

## Current State (Bottleneck)

**Instance: i-0e2a5f8e56fdaa318 (3.226.97.70) - t3.medium**
- **Resources:** 2 vCPU, 4GB RAM, 30GB storage
- **Currently Running:**
  - 5 Besu nodes (validator-0 to 3 + sentry-0)
  - Blockscout stack (frontend, backend, postgres, redis, smart-contract-verifier)
  - Nginx reverse proxy
  - Potentially TLD dashboard

**Problem:** Resource contention between validators (need stability) and web services (need responsiveness)

---

## Recommended Architecture: Horizontal Scaling

### **Tier 1: Consensus Layer (Validators)**
**Instance:** i-0e2a5f8e56fdaa318 (3.226.97.70) - **Keep as t3.medium**
- **Purpose:** Pure validator operation
- **Services:**
  - 4 validators (unykorn-validator-0 to 3)
  - 1 sentry node (unykorn-sentry-0)
  - Minimal nginx (just for health checks)
- **Ports:**
  - 8545: RPC endpoint (rate-limited, internal only)
  - 8546: WebSocket (internal only)
  - 30303: P2P
- **Why:** Validators need predictable resources and uptime. No public traffic.

### **Tier 2: Explorer & Frontend (NEW)**
**Instance:** Launch new **t3.large** or **t3.xlarge**
- **Resources:** 
  - t3.large: 2 vCPU, 8GB RAM (~$60/month)
  - t3.xlarge: 4 vCPU, 16GB RAM (~$120/month)
- **Purpose:** All public-facing services
- **Services:**
  - Blockscout (full stack with postgres)
  - TLD dashboard (Next.js on port 3001)
  - Name service API
  - RWA analytics dashboard (future)
  - Nginx with SSL termination
- **Domains:**
  - scan.unykorn.org → Blockscout
  - tld.scan.unykorn.org → TLD dashboard
  - api.unykorn.org → API gateway
- **Why:** Public services need RAM for caching, fast response times, and isolation from validators

### **Tier 3: Monitoring & Metrics**
**Instance:** i-03405016d426695d1 (3.236.13.177) - **Keep as t3.micro**
- **Purpose:** Observability
- **Services:**
  - Prometheus
  - Grafana
  - Alertmanager
  - Custom health check scripts
- **Why:** Already configured, minimal resources needed

---

## Migration Steps (Zero Downtime)

### Phase 1: Launch Explorer Instance (30 minutes)

```bash
# 1. Launch new t3.large instance via AWS console
#    - AMI: Ubuntu 22.04
#    - Instance type: t3.large
#    - Security group: Allow 80, 443, 22
#    - Key pair: donkx-fastrun
#    - Storage: 50GB gp3
#    - Name: unykorn-explorer

# 2. Note new IP address (e.g., 54.x.x.x)

# 3. SSH to new instance
ssh -i "~/donk x/donkx-fastrun.pem" ubuntu@54.x.x.x

# 4. Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
sudo usermod -aG docker ubuntu

# 5. Install Docker Compose
sudo apt-get update
sudo apt-get install -y docker-compose-plugin

# 6. Reboot
sudo reboot
```

### Phase 2: Deploy Blockscout to New Instance (1 hour)

```bash
# From your Windows machine
$EXPLORER_IP = "54.x.x.x"  # New instance IP

# Copy Blockscout deployment script
scp -i "~/donk x/donkx-fastrun.pem" DEPLOY_SIMPLE_EXPLORER.sh ubuntu@$EXPLORER_IP:/tmp/

# SSH and deploy
ssh -i "~/donk x/donkx-fastrun.pem" ubuntu@$EXPLORER_IP

# Edit script to point RPC at validator instance
sudo vim /tmp/DEPLOY_SIMPLE_EXPLORER.sh
# Change RPC_URL to: http://3.226.97.70:8545

# Run deployment
sudo bash /tmp/DEPLOY_SIMPLE_EXPLORER.sh
```

### Phase 3: Deploy TLD Dashboard to New Instance (15 minutes)

```bash
# From your Windows machine
cd c:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337

# Update deployment script to use new explorer IP
$env:EXPLORER_IP = "54.x.x.x"

# Deploy dashboard
bash DEPLOY_TLD_DASHBOARD.sh $env:EXPLORER_IP
```

### Phase 4: Update DNS (5 minutes)

Update Cloudflare DNS to point to new explorer instance:

```
scan.unykorn.org     A    54.x.x.x  (new explorer IP)
tld.scan.unykorn.org A    54.x.x.x  (new explorer IP)
rpc.unykorn.org      A    3.226.97.70 (keep validators)
```

### Phase 5: Stop Blockscout on Validator Instance (5 minutes)

```bash
# SSH to validator instance
ssh -i "~/donk x/donkx-fastrun.pem" ubuntu@3.226.97.70

# Stop Blockscout containers (keep validators running)
cd /root/blockscout
sudo docker compose down

# Verify validators still running
cd /home/ubuntu/layer-1-unykorn/production
sudo docker compose -f docker-compose.production.yml ps
```

### Phase 6: Configure Rate Limiting on Validators (10 minutes)

Protect validator RPC from public abuse:

```bash
# SSH to validator instance
ssh -i "~/donk x/donkx-fastrun.pem" ubuntu@3.226.97.70

# Install nginx
sudo apt-get update
sudo apt-get install -y nginx

# Create rate-limited RPC proxy
sudo tee /etc/nginx/sites-available/rpc-proxy > /dev/null << 'EOF'
limit_req_zone $binary_remote_addr zone=rpc_limit:10m rate=10r/s;

server {
    listen 8545;
    
    location / {
        limit_req zone=rpc_limit burst=20 nodelay;
        
        # Only allow from explorer instance
        allow 54.x.x.x;  # Explorer IP
        allow 127.0.0.1;
        deny all;
        
        proxy_pass http://127.0.0.1:18545;  # Actual Besu RPC
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
EOF

# Enable config
sudo ln -s /etc/nginx/sites-available/rpc-proxy /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl restart nginx
```

---

## Alternative: Vertical Scaling (Faster, More Expensive)

If you want to keep everything on one instance:

### **Upgrade to t3.xlarge**

**Steps:**
1. Stop instance i-0e2a5f8e56fdaa318
2. Change instance type to t3.xlarge (4 vCPU, 16GB RAM)
3. Start instance
4. Deploy all services

**Cost:** ~$120/month (vs ~$60 for t3.medium)
**Pros:** Simple, no migration needed
**Cons:** Single point of failure, less scalable

---

## Cost Analysis

### Current Setup
```
t3.medium (validators + everything)  $60/month
t3.micro (metrics)                   $10/month
Total:                               $70/month
```

### Recommended Horizontal Setup
```
t3.medium (validators only)          $60/month
t3.large (explorer + dashboard)      $60/month
t3.micro (metrics)                   $10/month
Total:                               $130/month
```

### Vertical Scaling Alternative
```
t3.xlarge (everything)               $120/month
t3.micro (metrics)                   $10/month
Total:                               $130/month
```

**Same cost, but horizontal scaling is more production-ready.**

---

## Performance Comparison

| Metric | Current (t3.medium) | Horizontal (t3.medium + t3.large) | Vertical (t3.xlarge) |
|--------|---------------------|-----------------------------------|----------------------|
| Validator Stability | 6/10 | 10/10 | 8/10 |
| Explorer Response Time | 4/10 | 9/10 | 7/10 |
| Scalability | 2/10 | 10/10 | 5/10 |
| Cost | $70/mo | $130/mo | $130/mo |
| Single Point of Failure | Yes | No | Yes |

---

## Security Benefits of Horizontal Scaling

### Validator Instance (Internal)
- No public web services
- RPC endpoint only accessible from explorer instance
- Reduced attack surface
- No SSL certificate management needed

### Explorer Instance (Public)
- Handles all public traffic
- SSL termination
- Rate limiting
- DDoS protection via Cloudflare
- If compromised, validators remain safe

---

## Monitoring Setup

### Prometheus Targets (on metrics instance)

```yaml
scrape_configs:
  - job_name: 'validators'
    static_configs:
      - targets: ['3.226.97.70:9545']  # Besu metrics
    
  - job_name: 'explorer'
    static_configs:
      - targets: ['54.x.x.x:9090']  # Blockscout metrics
      
  - job_name: 'tld-dashboard'
    static_configs:
      - targets: ['54.x.x.x:3001']
```

### Alerts

```yaml
- alert: ValidatorDown
  expr: up{job="validators"} == 0
  for: 1m
  
- alert: ExplorerDown
  expr: up{job="explorer"} == 0
  for: 5m
  
- alert: HighMemoryUsage
  expr: node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes < 0.1
  for: 5m
```

---

## Disaster Recovery

### Backup Strategy

**Validator Instance:**
- Genesis file backed up to S3
- Validator keys backed up to encrypted S3
- Daily snapshots of entire instance

**Explorer Instance:**
- Blockscout postgres backed up daily
- TLD dashboard config in Git
- Can be fully rebuilt from scripts in 1 hour

### Recovery Time Objectives (RTO)

| Component | RTO | RPO |
|-----------|-----|-----|
| Validators | 15 minutes | 0 (no data loss) |
| Explorer | 1 hour | 24 hours |
| TLD Dashboard | 15 minutes | 0 (stateless) |

---

## Next Steps: Choose Your Path

### Option 1: Horizontal Scaling (Recommended)
```bash
# 1. Launch new t3.large instance
# 2. Run migration script (see Phase 1-6 above)
# 3. Update DNS
# 4. Monitor for 24 hours
# 5. Shutdown old Blockscout
```

### Option 2: Vertical Scaling (Simpler)
```bash
# 1. Stop instance i-0e2a5f8e56fdaa318
# 2. Change instance type to t3.xlarge
# 3. Start instance
# 4. Verify all services running
```

### Option 3: Keep Current Setup (Deploy Carefully)
```bash
# 1. Monitor memory usage closely
# 2. Deploy TLD dashboard with PM2 memory limits
# 3. Consider adding swap space
# 4. Plan migration when traffic increases
```

---

## Decision Matrix

| If you need... | Choose... |
|----------------|-----------|
| Production-grade stability | Horizontal Scaling |
| Fast deployment (today) | Vertical Scaling |
| Lowest cost | Keep current + optimize |
| Best security | Horizontal Scaling |
| Easiest management | Vertical Scaling |

---

Built for Unykorn Sovereign L1 🦄
