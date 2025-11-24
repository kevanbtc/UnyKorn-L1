# 🚀 Quick Deploy: Unified Explorer

**Deploy the complete Unykorn explorer stack in 5 minutes**

---

## Prerequisites ✅

- [ ] Main cluster running at 3.226.97.70
- [ ] SSH access with `donkx-fastrun.pem`
- [ ] Git repo synced to GitHub
- [ ] Cloudflare tunnel configured

---

## Step-by-Step Deployment

### 1️⃣ Package TLD Dashboard

```powershell
# From: C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337

cd blockscout-tld-dashboard
tar -czf ..\tld-dashboard.tar.gz *
cd ..
```

### 2️⃣ Upload Files to Server

```powershell
$KEY = "C:\Users\Kevan\donk x\donkx-fastrun.pem"
$SERVER = "ubuntu@3.226.97.70"

# Upload TLD Dashboard
scp -i $KEY tld-dashboard.tar.gz ${SERVER}:/tmp/

# Upload configs
scp -i $KEY explorer\config\contracts.json ${SERVER}:/tmp/
scp -i $KEY explorer\config\tlds-with-contracts.json ${SERVER}:/tmp/

# Upload deployment script
scp -i $KEY DEPLOY_UNIFIED_EXPLORER.sh ${SERVER}:/tmp/
```

### 3️⃣ Deploy on Server

```powershell
# SSH to server
ssh -i $KEY $SERVER

# Run deployment script
sudo bash /tmp/DEPLOY_UNIFIED_EXPLORER.sh
```

**Expected output:**
```
[1/6] Updating system contracts registry...
[2/6] Installing TLD configuration...
[3/6] Deploying Blockscout core explorer...
[4/6] Building TLD Dashboard application...
[5/6] Configuring TLD Dashboard container...
[6/6] Verifying deployment...

✓ UNIFIED EXPLORER DEPLOYMENT COMPLETE

Access Points:
  → Block Explorer:      https://scan.unykorn.org
  → TLD Dashboard:       http://3.226.97.70:3001
  → Control Deck:        http://3.226.97.70:3001/control-deck
```

### 4️⃣ Update Cloudflare Tunnel

Edit `cloudflare-tunnel.yml`:

```yaml
ingress:
  - hostname: scan.unykorn.org
    service: http://localhost:4000
  
  # Add this:
  - hostname: tld.unykorn.org
    service: http://localhost:3001
  
  - service: http_status:404
```

Restart tunnel:

```powershell
# Stop existing tunnel (if running)
# Then start with updated config:
cloudflared tunnel --config cloudflare-tunnel.yml run unykorn-mainnet
```

### 5️⃣ Verify Deployment

**Test locally on server:**
```bash
# Block Explorer
curl http://localhost:4000/api/v2/stats

# TLD Dashboard
curl http://localhost:3001/api/tlds

# Control Deck
curl http://localhost:3001/control-deck
```

**Test via Cloudflare:**
```
✅ https://scan.unykorn.org
✅ https://tld.unykorn.org
✅ https://tld.unykorn.org/control-deck
```

---

## What You Just Deployed 🎉

### Services Running

| Service | Port | Container | Purpose |
|---------|------|-----------|---------|
| **Blockscout Frontend** | 4000 | blockscout-frontend | Block explorer UI |
| **Blockscout Backend** | 4000 | blockscout-backend | API & indexer |
| **PostgreSQL** | 5432 | blockscout-postgres | Chain data |
| **Redis** | 6379 | blockscout-redis | Cache |
| **Nginx** | 80/443 | blockscout-proxy | Reverse proxy |
| **TLD Dashboard** | 3001 | unykorn-tld-dashboard | TLD/franchise UI |

### URLs Active

| URL | What It Shows |
|-----|---------------|
| `scan.unykorn.org` | Blocks, transactions, contracts |
| `tld.unykorn.org` | 155 TLDs, franchise slots |
| `tld.unykorn.org/control-deck` | **Unified 4-layer view** |

### Data Sources

- **Chain data**: Besu RPC at http://3.226.97.70:8545
- **TLD metadata**: `/root/explorer/config/tlds-with-contracts.json`
- **Contract registry**: `/root/explorer/config/contracts.json`
- **Franchise data**: `/root/config/franchises.json`

---

## Troubleshooting 🔧

### Issue: TLD Dashboard not starting

```bash
# Check logs
docker logs unykorn-tld-dashboard

# Common fix: rebuild
cd /root/blockscout-tld-dashboard
sudo docker compose down
sudo docker compose up -d --build
```

### Issue: Can't access via Cloudflare

```bash
# Check tunnel status
ps aux | grep cloudflared

# Restart tunnel
sudo systemctl restart cloudflared
# OR if running in terminal:
cloudflared tunnel --config cloudflare-tunnel.yml run unykorn-mainnet
```

### Issue: TLD API returns empty data

```bash
# Check config files exist
ls -la /root/explorer/config/

# Should see:
# - contracts.json
# - tlds-with-contracts.json

# If missing, re-upload and restart
scp explorer/config/*.json server:/tmp/
ssh server "sudo cp /tmp/*.json /root/explorer/config/"
ssh server "cd /root/blockscout-tld-dashboard && sudo docker compose restart"
```

### Issue: Blockscout not indexing

```bash
# Check Blockscout backend logs
docker logs blockscout-backend -f

# Check RPC connectivity
docker exec blockscout-backend curl http://host.docker.internal:8545 \
  -X POST -H "Content-Type: application/json" \
  --data '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}'

# Restart Blockscout
cd /root/blockscout
sudo docker compose restart
```

---

## Next Steps 🎯

### Immediate (5 minutes)

- [ ] Visit https://tld.unykorn.org/control-deck
- [ ] Verify all 4 layers showing data
- [ ] Test TLD filtering and search

### Short-term (1 hour)

- [ ] Deploy TLD contracts to get real addresses
- [ ] Update `tlds-with-contracts.json` with deployed addresses
- [ ] Restart TLD dashboard to pick up new contracts

### Medium-term (1 day)

- [ ] Add more TLD metadata (logos, external links)
- [ ] Implement real RPC calls for live stats
- [ ] Add franchise operator revenue tracking

---

## One-Liner Deployment

If you've already uploaded files once, you can redeploy with:

```bash
ssh -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "sudo bash /tmp/DEPLOY_UNIFIED_EXPLORER.sh"
```

---

## Success Checklist ✅

After deployment, you should have:

- [x] Blockscout indexing blocks from Besu
- [x] TLD Dashboard showing 155+ TLDs
- [x] Control Deck displaying 4-layer overview
- [x] Cloudflare tunnel routing traffic
- [x] All services healthy in `docker ps`

**If all checked: You now have One Badass Explorer™ 🦄**

---

**Need help?** Check `UNIFIED_EXPLORER_README.md` for detailed docs.
