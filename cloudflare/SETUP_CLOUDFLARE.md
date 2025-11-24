# Cloudflare Tunnel Setup for rpc.unykorn.org

## Overview

Cloudflare Tunnel (formerly Argo Tunnel) creates a secure, outbound-only connection from your AWS validator to Cloudflare's edge network, exposing your RPC endpoint as `rpc.unykorn.org` without opening inbound ports.

**Benefits:**
- ✅ DDoS protection (Cloudflare absorbs attacks)
- ✅ Rate limiting (prevent RPC abuse)
- ✅ SSL/TLS termination (automatic HTTPS)
- ✅ Zero-Trust firewall (no exposed ports)
- ✅ Global CDN (low-latency access worldwide)
- ✅ Web Application Firewall (WAF)

---

## Prerequisites

1. Cloudflare account (free tier works)
2. Domain name managed by Cloudflare DNS (e.g., `unykorn.org`)
3. SSH access to AWS validator at `3.226.97.70`
4. Validator RPC running on `http://localhost:8545`

---

## Step 1: Install Cloudflared on AWS Validator

SSH into your AWS validator:

```bash
ssh -i your-key.pem ubuntu@3.226.97.70
```

Install `cloudflared`:

```bash
# Download cloudflared
wget https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb

# Install
sudo dpkg -i cloudflared-linux-amd64.deb

# Verify installation
cloudflared --version
```

---

## Step 2: Authenticate Cloudflared

Authenticate with your Cloudflare account:

```bash
cloudflared tunnel login
```

This will:
1. Open a browser window (or give you a URL)
2. Ask you to select your domain (`unykorn.org`)
3. Download a certificate to `~/.cloudflared/cert.pem`

---

## Step 3: Create a Tunnel

Create a named tunnel for your RPC:

```bash
cloudflared tunnel create unykorn-rpc
```

This will:
- Generate a tunnel UUID (save this!)
- Create credentials file: `~/.cloudflared/<TUNNEL_ID>.json`

**Example output:**
```
Tunnel credentials written to: /home/ubuntu/.cloudflared/abc123-def456-ghi789.json
```

**Note the Tunnel ID** (e.g., `abc123-def456-ghi789`)

---

## Step 4: Create Tunnel Configuration

Create config file:

```bash
sudo mkdir -p /etc/cloudflared
sudo nano /etc/cloudflared/config.yml
```

Paste this configuration:

```yaml
tunnel: abc123-def456-ghi789  # Replace with your Tunnel ID
credentials-file: /home/ubuntu/.cloudflared/abc123-def456-ghi789.json

ingress:
  # Route rpc.unykorn.org to local Besu RPC
  - hostname: rpc.unykorn.org
    service: http://localhost:8545
    originRequest:
      noTLSVerify: true
      connectTimeout: 30s
      keepAliveTimeout: 90s
  
  # Catch-all rule (required)
  - service: http_status:404
```

**Replace:**
- `abc123-def456-ghi789` with your actual Tunnel ID
- `/home/ubuntu/.cloudflared/abc123-def456-ghi789.json` with your credentials path

Save and exit (`Ctrl+X`, then `Y`, then `Enter`)

---

## Step 5: Configure DNS in Cloudflare

Add DNS CNAME record pointing to your tunnel:

```bash
cloudflared tunnel route dns unykorn-rpc rpc.unykorn.org
```

This creates a CNAME record:
```
rpc.unykorn.org  →  abc123-def456-ghi789.cfargotunnel.com
```

**Verify in Cloudflare Dashboard:**
1. Go to your domain DNS settings
2. You should see `rpc` CNAME record
3. Ensure "Proxy status" is **ENABLED (orange cloud)**

---

## Step 6: Test the Tunnel

Start the tunnel manually (for testing):

```bash
cloudflared tunnel --config /etc/cloudflared/config.yml run unykorn-rpc
```

**From another machine**, test RPC access:

```bash
curl -X POST https://rpc.unykorn.org \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_chainId","params":[],"id":1}'
```

**Expected response:**
```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "result": "0x539"
}
```

(`0x539` = 1337 in hex)

If this works, proceed to install as a service.

Press `Ctrl+C` to stop the test.

---

## Step 7: Install as Systemd Service

Create systemd service file:

```bash
sudo cloudflared service install
```

This installs cloudflared as a service that:
- Starts automatically on boot
- Restarts on failure
- Runs in the background

Enable and start the service:

```bash
sudo systemctl enable cloudflared
sudo systemctl start cloudflared
```

Check status:

```bash
sudo systemctl status cloudflared
```

**Expected output:**
```
● cloudflared.service - cloudflared
   Loaded: loaded (/etc/systemd/system/cloudflared.service; enabled)
   Active: active (running)
```

View logs:

```bash
sudo journalctl -u cloudflared -f
```

---

## Step 8: Configure Cloudflare Firewall Rules (Optional)

Protect your RPC from abuse:

### Rate Limiting

In Cloudflare Dashboard:
1. Go to **Security > WAF > Rate limiting rules**
2. Create rule:
   - **Name:** RPC Rate Limit
   - **When incoming requests match:**
     - Hostname equals `rpc.unykorn.org`
   - **Then:**
     - Block for 60 seconds
   - **With the following response:**
     - HTTP 429 (Too Many Requests)
   - **Threshold:** 100 requests per 10 seconds

### Block Bots

In Cloudflare Dashboard:
1. Go to **Security > Bots**
2. Enable **Bot Fight Mode** (free tier)
3. Or configure **Super Bot Fight Mode** (paid)

### IP Access Rules

Block known malicious IPs:
1. Go to **Security > WAF > Custom rules**
2. Create rule:
   - **Name:** Block Known Attackers
   - **When incoming requests match:**
     - Hostname equals `rpc.unykorn.org`
     - AND IP address is in `Threat Score Greater Than 10`
   - **Then:** Block

---

## Step 9: Update Application RPC URLs

Update your contract deployment scripts and dApp to use:

```javascript
const RPC_URL = "https://rpc.unykorn.org";
```

**Benefits:**
- Public access without exposing AWS IP
- Automatic SSL (no certificate management)
- DDoS protection
- Rate limiting
- Global CDN

---

## Step 10: Monitor Tunnel Health

Check tunnel status:

```bash
cloudflared tunnel info unykorn-rpc
```

View active connections:

```bash
cloudflared tunnel list
```

Check Cloudflare Analytics:
1. Go to Cloudflare Dashboard
2. Navigate to **Analytics & Logs**
3. Filter by hostname: `rpc.unykorn.org`
4. View requests, bandwidth, threats blocked

---

## Troubleshooting

### Tunnel Not Connecting

Check service status:
```bash
sudo systemctl status cloudflared
sudo journalctl -u cloudflared -n 50
```

Common issues:
- **Credentials file path incorrect:** Update `/etc/cloudflared/config.yml`
- **Tunnel ID mismatch:** Verify Tunnel ID in config matches `cloudflared tunnel list`
- **Firewall blocking outbound:** Cloudflared needs outbound HTTPS (443) access

### RPC Not Responding

Check Besu RPC is running:
```bash
curl http://localhost:8545 \
  -X POST \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_chainId","params":[],"id":1}'
```

If Besu RPC is down:
```bash
docker logs besu-validator1
```

### DNS Not Resolving

Check CNAME record:
```bash
dig rpc.unykorn.org
```

Expected:
```
rpc.unykorn.org.  300  IN  CNAME  abc123-def456-ghi789.cfargotunnel.com.
```

If missing, re-run:
```bash
cloudflared tunnel route dns unykorn-rpc rpc.unykorn.org
```

---

## Security Best Practices

1. **Enable Cloudflare WAF:** Block common attack patterns
2. **Rate Limit RPC Methods:** Limit expensive methods like `eth_call`, `debug_traceTransaction`
3. **Disable Admin Methods:** Ensure `ADMIN` API is not exposed via tunnel
4. **Monitor Usage:** Set up alerts for unusual traffic spikes
5. **Rotate Tunnel Credentials:** Periodically regenerate tunnel credentials

---

## Backup and Recovery

### Backup Tunnel Credentials

```bash
# From AWS validator
sudo cp ~/.cloudflared/*.json ~/cloudflared-backup/
sudo cp /etc/cloudflared/config.yml ~/cloudflared-backup/
```

Download to local machine:
```bash
scp -i your-key.pem ubuntu@3.226.97.70:~/cloudflared-backup/* ./backups/cloudflare/
```

### Restore Tunnel on New Validator

```bash
# On new validator
sudo mkdir -p /etc/cloudflared
sudo mkdir -p ~/.cloudflared

# Upload credentials
scp -i your-key.pem ./backups/cloudflare/*.json ubuntu@NEW_IP:~/.cloudflared/
scp -i your-key.pem ./backups/cloudflare/config.yml ubuntu@NEW_IP:/tmp/

# Move config
sudo mv /tmp/config.yml /etc/cloudflared/

# Install and start
sudo cloudflared service install
sudo systemctl enable cloudflared
sudo systemctl start cloudflared
```

---

## Cost

**Free Tier:**
- Unlimited bandwidth
- Unlimited concurrent connections
- Basic DDoS protection
- SSL/TLS termination

**No additional cost** for Cloudflare Tunnel usage.

---

## Final Verification

Test from external network:

```bash
# Check HTTPS works
curl -X POST https://rpc.unykorn.org \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}'

# Check chain ID
curl -X POST https://rpc.unykorn.org \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_chainId","params":[],"id":1}'

# Check peer count
curl -X POST https://rpc.unykorn.org \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"net_peerCount","params":[],"id":1}'
```

**All three should return valid JSON-RPC responses.**

---

## Documentation

- [Cloudflare Tunnel Docs](https://developers.cloudflare.com/cloudflare-one/connections/connect-apps/)
- [Cloudflared GitHub](https://github.com/cloudflare/cloudflared)
- [Besu RPC API Docs](https://besu.hyperledger.org/en/stable/Reference/API-Methods/)

---

**Your RPC is now globally accessible, DDoS-protected, and rate-limited at `https://rpc.unykorn.org`** 🚀
