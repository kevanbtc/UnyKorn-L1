# Erigon + Otterscan Integration Playbook

**Document Version:** 1.0  
**Last Updated:** November 24, 2025  
**Owner:** Infrastructure Team  
**Classification:** Operations Manual

---

## Executive Summary

This playbook provides step-by-step procedures for deploying and validating Otterscan blockchain explorer against an Erigon node backend. Otterscan requires specific Erigon RPC extensions that are not available in standard Ethereum clients (Geth, Nethermind, Besu).

**Critical Requirement:** Otterscan **ONLY** works with Erigon's patched `rpcdaemon` with `erigon_*` namespace enabled.

---

## Objective

Deploy a fully functional blockchain explorer that provides:
- Real-time block and transaction browsing
- Address balance lookups
- Contract interaction history
- Network statistics and health metrics

---

## Prerequisites

### System Requirements
- **OS:** Linux (Ubuntu 20.04+ recommended)
- **RAM:** Minimum 16GB (32GB recommended for mainnet)
- **Storage:** SSD with 2TB+ available space
- **Network:** Stable internet connection with open ports 8545, 8546

### Software Dependencies
- **Erigon:** Latest stable release from [github.com/ledgerwatch/erigon](https://github.com/ledgerwatch/erigon)
- **rpcdaemon:** Erigon's patched RPC daemon (included in Erigon repo)
- **Otterscan:** Latest release from [github.com/otterscan/otterscan](https://github.com/otterscan/otterscan)
- **Docker + Docker Compose:** For containerized deployment

### Access Requirements
- SSH access to validator/archive node
- Sudo privileges for service management
- Firewall rules allowing HTTP/HTTPS traffic

---

## Procedure

### Phase 1: Erigon Node Deployment

#### 1.1 Download and Build Erigon
```bash
cd /opt
git clone https://github.com/ledgerwatch/erigon.git
cd erigon
git checkout v2.60.0  # Use latest stable tag
make erigon rpcdaemon
```

#### 1.2 Configure Erigon
Create systemd service at `/etc/systemd/system/erigon.service`:
```ini
[Unit]
Description=Erigon Ethereum Node
After=network.target

[Service]
Type=simple
User=ethereum
ExecStart=/opt/erigon/build/bin/erigon \
  --datadir=/data/erigon \
  --chain=mainnet \
  --http=false \
  --private.api.addr=localhost:9090 \
  --metrics \
  --metrics.addr=0.0.0.0 \
  --metrics.port=6060

Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
```

#### 1.3 Start Erigon
```bash
sudo systemctl daemon-reload
sudo systemctl enable erigon
sudo systemctl start erigon
sudo systemctl status erigon
```

**Validation:** Check logs for sync progress:
```bash
sudo journalctl -u erigon -f
```

---

### Phase 2: rpcdaemon with Otterscan Patches

#### 2.1 Build Patched rpcdaemon
```bash
cd /opt/erigon
make rpcdaemon
```

**Critical:** The rpcdaemon binary **MUST** be built from the Erigon repository. Pre-built binaries may lack Otterscan-required APIs.

#### 2.2 Configure rpcdaemon
Create systemd service at `/etc/systemd/system/rpcdaemon.service`:
```ini
[Unit]
Description=Erigon RPC Daemon
After=erigon.service
Requires=erigon.service

[Service]
Type=simple
User=ethereum
ExecStart=/opt/erigon/build/bin/rpcdaemon \
  --datadir=/data/erigon \
  --private.api.addr=localhost:9090 \
  --http.addr=0.0.0.0 \
  --http.port=8545 \
  --http.vhosts=* \
  --http.corsdomain=* \
  --http.api=eth,erigon,web3,net,debug,trace \
  --ws

Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
```

**Key Parameters:**
- `--http.api=eth,erigon,web3,net` → **MUST include `erigon` namespace**
- `--private.api.addr` → Must match Erigon's `--private.api.addr`
- `--http.corsdomain=*` → Required for browser access

#### 2.3 Start rpcdaemon
```bash
sudo systemctl daemon-reload
sudo systemctl enable rpcdaemon
sudo systemctl start rpcdaemon
sudo systemctl status rpcdaemon
```

**Validation:** Test RPC endpoints:
```bash
# Standard Ethereum RPC
curl -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}'

# Erigon-specific RPC (REQUIRED for Otterscan)
curl -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"erigon_getHeaderByNumber","params":["latest"],"id":1}'
```

**Expected Output:**
- `eth_blockNumber`: Returns current block height as hex
- `erigon_getHeaderByNumber`: Returns block header object

**❌ Failure Indicator:** If `erigon_getHeaderByNumber` returns `"method not found"`, rpcdaemon is **NOT** properly patched or `erigon` namespace is missing from `--http.api`.

---

### Phase 3: Otterscan Deployment

#### 3.1 Create Configuration File
Create `/opt/otterscan/config.json`:
```json
{
  "backend": "rpc",
  "apiLevel": 0,
  "erigonURL": "http://localhost:8545",
  "beaconAPI": "",
  "assetsURLPrefix": "",
  "experimental": ""
}
```

**For Public RPC (via Cloudflare/reverse proxy):**
```json
{
  "backend": "rpc",
  "apiLevel": 0,
  "erigonURL": "https://rpc.yourdomain.com",
  "beaconAPI": "",
  "assetsURLPrefix": "",
  "experimental": ""
}
```

#### 3.2 Docker Compose Configuration
Create `/opt/otterscan/docker-compose.yml`:
```yaml
version: '3.8'

services:
  otterscan:
    image: otterscan/otterscan:latest
    container_name: otterscan
    ports:
      - "5100:80"
    volumes:
      - ./config.json:/usr/share/nginx/html/config.json:ro
    environment:
      - ERIGON_URL=http://host.docker.internal:8545
    restart: unless-stopped
```

#### 3.3 Deploy Otterscan
```bash
cd /opt/otterscan
docker compose up -d
docker compose logs -f
```

**Validation:** Check container health:
```bash
docker ps | grep otterscan
docker exec otterscan cat /usr/share/nginx/html/config.json
```

---

### Phase 4: Reverse Proxy & SSL (Production)

#### 4.1 Nginx Configuration
Create `/etc/nginx/sites-available/otterscan`:
```nginx
server {
    listen 80;
    server_name scan.yourdomain.com;
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name scan.yourdomain.com;

    ssl_certificate /etc/letsencrypt/live/scan.yourdomain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/scan.yourdomain.com/privkey.pem;

    location / {
        proxy_pass http://localhost:5100;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

```bash
sudo ln -s /etc/nginx/sites-available/otterscan /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
```

---

## Validation & Testing

### Level 1: Component Health Checks
```bash
# Erigon sync status
curl -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_syncing","params":[],"id":1}'

# rpcdaemon availability
curl -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"web3_clientVersion","params":[],"id":1}'

# Otterscan container
docker exec otterscan curl -s http://localhost:80 | grep -q "Otterscan" && echo "OK"
```

### Level 2: Functional Testing
1. **Open Otterscan UI:** `https://scan.yourdomain.com`
2. **Verify Home Page:** Should display current block number and recent blocks
3. **Search Test:**
   - Enter latest block number → Should show block details
   - Enter known address → Should show balance and transactions
   - Enter known tx hash → Should show transaction details
4. **Advanced Features:**
   - Contract verification links work
   - Transaction trace viewer loads
   - Address analytics display

### Level 3: Performance Benchmarks
- **Page Load Time:** < 3 seconds for home page
- **Block Search:** < 1 second response
- **Transaction Details:** < 2 seconds for complex contracts
- **API Latency:** `eth_blockNumber` < 100ms

---

## Common Issues & Resolution

### Issue 1: "It is an ETH node but not Erigon"

**Root Cause:** rpcdaemon not exposing `erigon_*` namespace.

**Resolution:**
1. Verify rpcdaemon was built from Erigon repo:
   ```bash
   /opt/erigon/build/bin/rpcdaemon --version
   ```
2. Check `--http.api` flag includes `erigon`:
   ```bash
   ps aux | grep rpcdaemon
   ```
3. Test `erigon_getHeaderByNumber` manually:
   ```bash
   curl -X POST http://localhost:8545 \
     -H "Content-Type: application/json" \
     -d '{"jsonrpc":"2.0","method":"erigon_getHeaderByNumber","params":["latest"],"id":1}'
   ```
4. If still failing, rebuild rpcdaemon:
   ```bash
   cd /opt/erigon
   make clean
   make rpcdaemon
   sudo systemctl restart rpcdaemon
   ```

### Issue 2: Otterscan Shows "Connection Error"

**Root Cause:** Incorrect RPC URL or CORS policy.

**Resolution:**
1. Verify config.json is mounted correctly:
   ```bash
   docker exec otterscan cat /usr/share/nginx/html/config.json
   ```
2. Check CORS headers in rpcdaemon:
   ```bash
   curl -v http://localhost:8545
   ```
   Should include: `Access-Control-Allow-Origin: *`
3. Test RPC from browser console:
   ```javascript
   fetch('https://rpc.yourdomain.com', {
     method: 'POST',
     headers: {'Content-Type': 'application/json'},
     body: JSON.stringify({jsonrpc:'2.0',method:'eth_blockNumber',params:[],id:1})
   }).then(r => r.json()).then(console.log)
   ```

### Issue 3: Slow Performance / Timeouts

**Root Cause:** Erigon not fully synced or insufficient resources.

**Resolution:**
1. Check Erigon sync status:
   ```bash
   sudo journalctl -u erigon | grep "Imported"
   ```
2. Verify disk I/O is not saturated:
   ```bash
   iostat -x 1
   ```
3. Increase rpcdaemon resources (if containerized):
   ```yaml
   resources:
     limits:
       memory: 8G
       cpus: "4"
   ```

### Issue 4: Malformed JSON in config.json

**Root Cause:** Shell escaping issues during config file creation.

**Resolution:**
Use heredoc with literal markers to avoid escaping:
```bash
cat > /opt/otterscan/config.json << 'EOF'
{
  "backend": "rpc",
  "apiLevel": 0,
  "erigonURL": "https://rpc.yourdomain.com",
  "beaconAPI": "",
  "assetsURLPrefix": "",
  "experimental": ""
}
EOF
```

Validate JSON syntax:
```bash
python3 -m json.tool /opt/otterscan/config.json
```

---

## Escalation Path

### Level 1: Self-Service (0-15 min)
- Review this playbook
- Check system logs (`journalctl -u erigon -u rpcdaemon`)
- Verify all validation steps

### Level 2: Team Support (15-60 min)
- Post issue in team Slack channel with:
  - Output of validation commands
  - Relevant log snippets
  - Screenshot of error (if UI issue)
- Consult with Infrastructure Lead

### Level 3: Vendor/Community (1-24 hours)
- Open GitHub issue on:
  - Erigon: `github.com/ledgerwatch/erigon/issues`
  - Otterscan: `github.com/otterscan/otterscan/issues`
- Join Discord/Telegram for real-time help
- Include full system specs and reproduction steps

---

## Maintenance Schedule

### Daily
- Monitor Erigon sync status
- Check rpcdaemon error logs
- Verify Otterscan uptime (automated health check)

### Weekly
- Review disk space usage (Erigon data grows ~500GB/year)
- Update Otterscan Docker image if new release available
- Test backup restore procedure

### Monthly
- Update Erigon to latest stable release
- Review and archive old logs
- Performance benchmark regression testing

### Quarterly
- Full disaster recovery drill
- Security audit of exposed endpoints
- Capacity planning review

---

## Security Considerations

### Network Security
- **DO NOT** expose Erigon's `--private.api.addr` to the internet
- **DO** use Cloudflare or similar for DDoS protection
- **DO** implement rate limiting on RPC endpoints (e.g., 100 req/sec per IP)

### Access Control
- Restrict SSH access to infrastructure team only
- Use firewall rules to limit RPC access:
  ```bash
  sudo ufw allow from 10.0.0.0/8 to any port 8545
  sudo ufw deny 8545
  ```
- Enable fail2ban for SSH brute-force protection

### Monitoring
- Set up Prometheus metrics scraping:
  - Erigon: `http://localhost:6060/debug/metrics/prometheus`
  - rpcdaemon: `--metrics --metrics.addr=0.0.0.0 --metrics.port=6061`
- Configure alerts for:
  - Erigon sync falling behind (> 10 blocks)
  - rpcdaemon error rate > 1%
  - Otterscan downtime > 5 minutes

---

## References

- **Erigon Documentation:** https://github.com/ledgerwatch/erigon#readme
- **Otterscan Docs:** https://docs.otterscan.io/
- **rpcdaemon API Reference:** https://github.com/ledgerwatch/erigon/tree/devel/cmd/rpcdaemon
- **Unykorn Infrastructure Guide:** `INFRASTRUCTURE_GUIDE.md`

---

## Appendix A: Quick Reference Commands

```bash
# Check all services
sudo systemctl status erigon rpcdaemon nginx

# View logs in real-time
sudo journalctl -u erigon -u rpcdaemon -f

# Restart stack
sudo systemctl restart erigon
sleep 30  # Wait for Erigon to initialize
sudo systemctl restart rpcdaemon
docker compose -f /opt/otterscan/docker-compose.yml restart

# Test RPC endpoint
curl -X POST https://rpc.yourdomain.com \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}'

# Check Otterscan config
docker exec otterscan cat /usr/share/nginx/html/config.json | jq
```

---

## Appendix B: Architecture Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                         Internet                             │
└──────────────────────┬──────────────────────────────────────┘
                       │
                       │ HTTPS (443)
                       ▼
              ┌─────────────────┐
              │   Cloudflare    │
              │   (DDoS/CDN)    │
              └────────┬─────────┘
                       │
                       │ HTTPS (443)
                       ▼
              ┌─────────────────┐
              │  Nginx Reverse  │
              │     Proxy       │
              └────────┬─────────┘
                       │
         ┌─────────────┼─────────────┐
         │             │             │
         │ HTTP 5100   │             │ HTTP 8545
         ▼             ▼             ▼
┌────────────┐  ┌─────────────┐  ┌──────────────┐
│ Otterscan  │  │  rpcdaemon  │  │   Erigon     │
│ (Docker)   │  │  (systemd)  │  │  (systemd)   │
└────────────┘  └──────┬──────┘  └──────┬───────┘
                       │                │
                       │ gRPC 9090      │ Disk I/O
                       │                ▼
                       │         ┌──────────────┐
                       └────────►│  /data/erigon│
                                 │   (2TB SSD)  │
                                 └──────────────┘
```

---

**Document Control:**
- **Approved By:** Infrastructure Lead
- **Review Frequency:** Quarterly
- **Next Review:** February 24, 2026
- **Version History:**
  - v1.0 (Nov 24, 2025): Initial release

