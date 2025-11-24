# 🛡️ UNYKORN MAINNET PROTECTION PACKAGE

## 🟣 Chain ID 1337 - Sovereign Mainnet

**Status:** SEALED & PROTECTED  
**Genesis:** Immutable (sealed from AWS)  
**Validators:** AWS-hosted (keys sealed)  
**Contracts:** Deployed & immutable  
**Protection Date:** January 20, 2025

---

## 📋 Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Sealed Artifacts](#sealed-artifacts)
4. [Protection Mechanisms](#protection-mechanisms)
5. [Operational Scripts](#operational-scripts)
6. [Cloudflare RPC Protection](#cloudflare-rpc-protection)
7. [Emergency Recovery](#emergency-recovery)
8. [Security Best Practices](#security-best-practices)
9. [Appendix](#appendix)

---

## 1. Overview

This protection package ensures your **Chain ID 1337 mainnet** remains:

- ✅ **Immutable**: Genesis cannot be regenerated
- ✅ **Sovereign**: Validator keys are sealed and protected
- ✅ **Isolated**: Local Windows devnets cannot impersonate mainnet
- ✅ **Recoverable**: Complete backup and restore procedures
- ✅ **Monitored**: Health checks and alerting
- ✅ **Protected**: Cloudflare DDoS and rate limiting

### What This Package Prevents

| ❌ Threat | 🛡️ Protection |
|:----------|:--------------|
| Accidental genesis regeneration | `mainnet-lock.flag` checked by all scripts |
| Local devnet using Chain ID 1337 | Scripts refuse to start local validators |
| Validator key loss | Keys sealed in `validators/` directory |
| State loss from Docker wipes | Named volumes persist data |
| RPC abuse/DDoS | Cloudflare Tunnel with rate limiting |
| Contract redeployment | Deployment addresses locked in audit docs |
| Chain forks | Static bootnodes and sealed genesis |

---

## 2. Architecture

### Network Topology

```
┌─────────────────────────────────────────────────────────────┐
│                    UNYKORN MAINNET (1337)                   │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  ┌────────────────┐              ┌────────────────┐        │
│  │  Validator #1  │◄────P2P─────►│  Validator #2  │        │
│  │  AWS EC2       │              │  AWS EC2       │        │
│  │  3.226.97.70   │              │  (Optional)    │        │
│  └────────┬───────┘              └────────────────┘        │
│           │                                                 │
│           │ RPC (8545)                                      │
│           ▼                                                 │
│  ┌─────────────────┐                                        │
│  │  Cloudflare     │                                        │
│  │  Tunnel         │                                        │
│  └────────┬────────┘                                        │
│           │                                                 │
│           │ HTTPS                                           │
│           ▼                                                 │
│  ┌─────────────────┐                                        │
│  │ rpc.unykorn.org │  (DDoS Protected)                     │
│  └─────────────────┘                                        │
│           │                                                 │
│           │                                                 │
│           ▼                                                 │
│  ┌─────────────────┐                                        │
│  │  dApps, Wallets │                                        │
│  │  Users          │                                        │
│  └─────────────────┘                                        │
└─────────────────────────────────────────────────────────────┘
```

### File Structure

```
unykorn-mainnet-1337/
├── genesis-final.json              # Sealed genesis (IMMUTABLE)
├── static-nodes.json               # Bootnode list (SEALED)
├── mainnet-lock.flag               # Protection flag
├── docker-compose-mainnet.yml      # Production compose file
│
├── validators/
│   ├── validator1.key              # Validator #1 private key (SEALED)
│   ├── validator1.key.pub          # Validator #1 public key
│   └── validator2.key              # Validator #2 private key (SEALED)
│
├── cloudflare/
│   └── SETUP_CLOUDFLARE.md         # RPC tunnel setup instructions
│
├── backups/
│   └── mainnet_backup_YYYYMMDD/    # Timestamped backups
│
├── EXTRACT_FROM_AWS.ps1            # Extract sealed data from AWS
├── STOP_LOCAL_DEVNET.ps1           # Shut down Windows devnet
├── START_MAINNET.ps1               # Start validators (AWS only)
├── STOP_MAINNET.ps1                # Stop validators gracefully
├── BACKUP_MAINNET.ps1              # Backup blockchain data
└── MAINNET_PROTECTION.md           # This file
```

---

## 3. Sealed Artifacts

### 3.1 Genesis File (`genesis-final.json`)

**Purpose:** Defines the immutable blockchain parameters

**Key Fields:**
- `chainId`: 1337 (Unykorn Mainnet)
- `qbft.blockperiodseconds`: 2 (2-second block time)
- `qbft.epochlength`: 30000 (validator set rotation)

**Protection:**
- Extracted once from AWS validator #1
- Never regenerated
- All validators use identical copy
- Read-only mount in Docker containers

**Validation:**
```powershell
# Compute genesis hash
$genesisContent = Get-Content "genesis-final.json" -Raw
$sha256 = [System.Security.Cryptography.SHA256]::Create()
$hash = $sha256.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($genesisContent))
$genesisHash = [BitConverter]::ToString($hash).Replace("-", "").ToLower()
Write-Host "Genesis Hash: $genesisHash"
```

### 3.2 Validator Keys (`validators/validator1.key`)

**Purpose:** Sovereign identity for validator nodes

**Format:** 64-character hex string (32 bytes)

**Protection:**
- Extracted once from AWS
- Never regenerated
- Stored offline in encrypted backup
- Never committed to git
- Read-only mount in Docker containers

**Key Derivation:**
```
Private Key (key)  →  Public Key (key.pub)  →  Enode URL
```

**Security:**
- If key is lost: **Validator identity is lost forever**
- If key is compromised: **Attacker can impersonate validator**
- Backup locations:
  - AWS validator: `/opt/unykorn/besu/data/key`
  - Local sealed: `validators/validator1.key`
  - Encrypted USB: **Required**
  - Cloud backup: **Optional (encrypted only)**

### 3.3 Static Nodes (`static-nodes.json`)

**Purpose:** Permanent bootnode list for P2P discovery

**Format:** Array of enode URLs

**Example:**
```json
[
  "enode://abc123...def456@3.226.97.70:30303",
  "enode://ghi789...jkl012@3.226.97.71:30303"
]
```

**Protection:**
- Extracted from AWS
- Prevents chain forks
- Ensures validators always find each other
- Can be updated if validator IPs change

---

## 4. Protection Mechanisms

### 4.1 Mainnet Lock Flag

**File:** `mainnet-lock.flag`

**Purpose:** Signal to all scripts that Chain ID 1337 is protected

**Contents:**
```
MAINNET_LOCKED=true
CHAIN_ID=1337
GENESIS_SEALED=genesis-final.json
VALIDATOR_KEYS_SEALED=validators/validator1.key
```

**Enforcement:**
- All deployment scripts check for this flag
- If present and `CHAIN_ID=1337`, scripts **REFUSE** to:
  - Generate new genesis
  - Regenerate validator keys
  - Start local validators
  - Redeploy contracts
  - Reset blockchain state

**Override (Emergency Only):**
```powershell
# DO NOT DO THIS unless you know what you're doing
Remove-Item "mainnet-lock.flag"
```

### 4.2 Named Docker Volumes

**Purpose:** Persist blockchain data across container restarts

**Volumes:**
- `unykorn_mainnet_validator1_data`
- `unykorn_mainnet_validator2_data`

**Benefits:**
- Data survives `docker-compose down`
- Data survives container deletion
- Data survives Docker system prune
- Data can be backed up via `docker run` tar export

**Removal (Caution):**
```bash
# This DELETES all blockchain data
docker volume rm unykorn_mainnet_validator1_data
```

### 4.3 Read-Only Mounts

**Purpose:** Prevent accidental modification of sealed artifacts

**Docker Compose Configuration:**
```yaml
volumes:
  - ./genesis-final.json:/var/lib/besu/genesis.json:ro  # Read-only
  - ./validators/validator1.key:/var/lib/besu/data/key:ro  # Read-only
```

**Effect:**
- Genesis and keys cannot be modified from inside container
- Even if Besu is compromised, sealed files remain intact

### 4.4 Automatic Restart Policy

**Docker Compose Configuration:**
```yaml
restart: unless-stopped
```

**Behavior:**
- Container restarts automatically on failure
- Container does NOT restart if manually stopped
- Survives Docker daemon restarts
- Survives server reboots

---

## 5. Operational Scripts

### 5.1 EXTRACT_FROM_AWS.ps1

**Purpose:** One-time extraction of sealed data from live AWS validators

**Usage:**
```powershell
.\EXTRACT_FROM_AWS.ps1 -KeyPath "C:\path\to\your-key.pem"
```

**What It Does:**
1. SSH into AWS validator #1 at `3.226.97.70`
2. Extract `genesis.json` from `/opt/unykorn/besu/data/genesis.json`
3. Extract validator key from `/opt/unykorn/besu/data/key`
4. Extract `static-nodes.json`
5. Validate all files (JSON parsing, Chain ID check)
6. Save to local `unykorn-mainnet-1337/` directory

**When To Run:**
- **Once** during initial mainnet sealing
- After replacing AWS validator hardware
- After disaster recovery

**CRITICAL:** This does NOT modify AWS - it only reads and preserves data.

### 5.2 STOP_LOCAL_DEVNET.ps1

**Purpose:** Shut down Windows devnets that might impersonate mainnet

**Usage:**
```powershell
.\STOP_LOCAL_DEVNET.ps1
```

**What It Does:**
1. Stop all Docker containers
2. Identify Besu-related containers
3. Optionally remove containers
4. Optionally prune Docker system
5. Identify local Besu data directories
6. Optionally delete local blockchain data

**When To Run:**
- After sealing mainnet (one-time)
- If you accidentally start a local devnet
- Before connecting to mainnet from Windows machine

**Effect:**
- Windows machine can no longer run Chain ID 1337
- Only AWS validators can run mainnet
- Prevents accidental SYSTEM_STATUS.md overwrites

### 5.3 START_MAINNET.ps1

**Purpose:** Start production validators with sealed genesis

**Usage:**
```powershell
.\START_MAINNET.ps1
```

**What It Does:**
1. Verify `mainnet-lock.flag` exists
2. Verify sealed artifacts (genesis, keys) exist
3. Pull latest Besu Docker image
4. Start `docker-compose-mainnet.yml`
5. Wait 30 seconds for initialization
6. Check RPC health (Chain ID 1337 verification)
7. Check peer count

**When To Run:**
- On AWS validator after reboot
- After stopping validators for maintenance
- After restoring from backup

**Pre-Flight Checks:**
- ✅ Docker running
- ✅ `genesis-final.json` exists
- ✅ `validators/validator1.key` exists
- ✅ `mainnet-lock.flag` exists

### 5.4 STOP_MAINNET.ps1

**Purpose:** Gracefully stop validators without data loss

**Usage:**
```powershell
# Stop containers (keep them)
.\STOP_MAINNET.ps1

# Stop and remove containers (keep volumes)
.\STOP_MAINNET.ps1 -Remove
```

**What It Does:**
1. Stop validator containers
2. Optionally remove containers
3. Preserve Docker volumes (blockchain data)

**When To Run:**
- Before server maintenance
- Before taking backups
- Before Docker system upgrades

**Data Safety:**
- ✅ Blockchain data preserved in volumes
- ✅ Genesis and keys remain sealed
- ✅ Can restart with `START_MAINNET.ps1`

### 5.5 BACKUP_MAINNET.ps1

**Purpose:** Create timestamped backups of all mainnet data

**Usage:**
```powershell
# Default backup location
.\BACKUP_MAINNET.ps1

# Custom backup location
.\BACKUP_MAINNET.ps1 -Destination "D:\Backups\Mainnet"
```

**What It Backs Up:**
- ✅ `genesis-final.json`
- ✅ `static-nodes.json`
- ✅ `mainnet-lock.flag`
- ✅ `validators/validator1.key`
- ✅ Validator #1 Docker volume (entire blockchain)
- ✅ Validator #2 Docker volume (if exists)

**Backup Format:**
```
backups/
└── mainnet_backup_20250120_143022/
    ├── genesis-final.json
    ├── static-nodes.json
    ├── mainnet-lock.flag
    ├── validators/
    │   └── validator1.key
    ├── validator1_data.tar.gz  (compressed blockchain)
    ├── validator2_data.tar.gz
    └── BACKUP_INFO.txt         (metadata)
```

**When To Run:**
- **Weekly** (automated via cron/Task Scheduler)
- Before major upgrades
- Before contract deployments
- Before infrastructure changes

**Backup Size:**
- Genesis + keys: < 1 MB
- Blockchain data: 1-100 GB (depends on chain age)

**Storage Recommendations:**
- 🟢 **Primary:** Local disk (fast restore)
- 🟢 **Secondary:** Encrypted USB drive (offline)
- 🟢 **Tertiary:** Cloud storage (encrypted S3, Backblaze)

---

## 6. Cloudflare RPC Protection

### 6.1 Purpose

Expose RPC endpoint as `https://rpc.unykorn.org` with:
- DDoS protection
- Rate limiting
- SSL/TLS termination
- Zero-Trust firewall
- No exposed AWS ports

### 6.2 Setup

See: `cloudflare/SETUP_CLOUDFLARE.md` for complete instructions.

**Quick Summary:**
1. Install `cloudflared` on AWS validator
2. Authenticate with Cloudflare
3. Create tunnel: `cloudflared tunnel create unykorn-rpc`
4. Configure tunnel to route `rpc.unykorn.org` → `localhost:8545`
5. Install as systemd service
6. Configure DNS CNAME in Cloudflare Dashboard

**Result:**
```
https://rpc.unykorn.org  →  Cloudflare Edge  →  AWS Validator:8545
```

### 6.3 Security Features

**Rate Limiting:**
- 100 requests per 10 seconds per IP
- Block for 60 seconds on violation

**Bot Protection:**
- Cloudflare Bot Fight Mode (free)
- Blocks known bots and scrapers

**IP Reputation:**
- Block IPs with threat score > 10
- Automatic malicious IP blocking

**WAF Rules:**
- Block SQL injection attempts
- Block XSS attempts
- Block common exploit patterns

### 6.4 Monitoring

**Cloudflare Analytics:**
- Total requests
- Threats blocked
- Bandwidth usage
- Top countries
- Top endpoints

**Alerts:**
- Set up alerts for >1000 requests/minute
- Set up alerts for threat spikes

---

## 7. Emergency Recovery

### 7.1 Scenario: Validator Key Lost

**Impact:** Cannot start validator, cannot participate in consensus

**Recovery:**
1. Restore from backup:
   ```powershell
   Copy-Item "backups\mainnet_backup_YYYYMMDD\validators\validator1.key" "validators\validator1.key"
   ```
2. Restart validator:
   ```powershell
   .\START_MAINNET.ps1
   ```

**Prevention:**
- Keep 3 copies of keys (3-2-1 backup rule)
- Store one copy offline (encrypted USB)
- Test restore quarterly

### 7.2 Scenario: Genesis File Corrupted

**Impact:** Validator cannot start, genesis hash mismatch

**Recovery:**
1. Restore from backup:
   ```powershell
   Copy-Item "backups\mainnet_backup_YYYYMMDD\genesis-final.json" "genesis-final.json"
   ```
2. Verify hash matches other validators
3. Restart validator

**Prevention:**
- Never modify genesis manually
- Keep backup copies
- Use read-only mounts

### 7.3 Scenario: Blockchain Data Corrupted

**Impact:** Validator cannot sync, database errors

**Recovery Option 1 (Fast Sync from Peer):**
1. Stop validator
2. Delete corrupted data:
   ```bash
   docker volume rm unykorn_mainnet_validator1_data
   ```
3. Restart validator (will sync from validator #2)

**Recovery Option 2 (Restore from Backup):**
1. Stop validator
2. Extract backup:
   ```bash
   docker run --rm \
     -v unykorn_mainnet_validator1_data:/data \
     -v ./backups/mainnet_backup_YYYYMMDD:/backup \
     ubuntu bash -c "cd /data && tar xzf /backup/validator1_data.tar.gz"
   ```
3. Restart validator

**Prevention:**
- Weekly backups
- Monitor disk health
- Use EBS snapshots on AWS

### 7.4 Scenario: AWS Validator Lost (EC2 Terminated)

**Impact:** No validators running, chain halted

**Recovery:**
1. Launch new EC2 instance
2. Install Docker
3. Copy sealed artifacts:
   ```bash
   scp -i key.pem genesis-final.json ubuntu@NEW_IP:~/
   scp -i key.pem validators/validator1.key ubuntu@NEW_IP:~/
   ```
4. Deploy validator with sealed artifacts
5. Update static-nodes.json with new IP
6. Restart validator

**Time to Recovery:** 30-60 minutes

**Prevention:**
- Multi-AZ deployment
- Automated backups
- Infrastructure-as-code (Terraform)

### 7.5 Scenario: All Validators Down

**Impact:** Chain halted, cannot process transactions

**Recovery:**
1. Start any validator with sealed genesis and keys
2. Chain resumes from last finalized block
3. No data loss (assuming volumes intact)

**Time to Recovery:** 5-10 minutes

**Prevention:**
- Run 4 validators across multiple clouds
- Geographic distribution
- Automated health checks with auto-restart

---

## 8. Security Best Practices

### 8.1 Key Management

**DO:**
- ✅ Keep 3 copies of validator keys (3-2-1 rule)
- ✅ Encrypt backups (AES-256 minimum)
- ✅ Store one copy offline (encrypted USB)
- ✅ Test restore procedure quarterly
- ✅ Document key locations

**DON'T:**
- ❌ Never commit keys to git
- ❌ Never store keys unencrypted in cloud
- ❌ Never share keys via email/Slack
- ❌ Never regenerate keys (loses identity)

### 8.2 Genesis Protection

**DO:**
- ✅ Seal genesis once from live validator
- ✅ Verify hash matches across all validators
- ✅ Use read-only Docker mounts
- ✅ Keep backup copies

**DON'T:**
- ❌ Never regenerate genesis
- ❌ Never manually edit genesis
- ❌ Never use different genesis per validator

### 8.3 Network Security

**DO:**
- ✅ Use Cloudflare Tunnel for RPC
- ✅ Enable rate limiting
- ✅ Enable WAF rules
- ✅ Monitor for attacks
- ✅ Use AWS Security Groups

**DON'T:**
- ❌ Don't expose RPC directly to internet
- ❌ Don't allow unlimited RPC requests
- ❌ Don't enable Admin API over public RPC
- ❌ Don't skip HTTPS/SSL

### 8.4 Operational Security

**DO:**
- ✅ Weekly automated backups
- ✅ Test restore procedures
- ✅ Monitor disk space
- ✅ Monitor peer count
- ✅ Set up alerting

**DON'T:**
- ❌ Don't run dev scripts on production
- ❌ Don't delete backups prematurely
- ❌ Don't ignore health check failures
- ❌ Don't skip software updates

---

## 9. Appendix

### 9.1 Contract Deployment Addresses (Chain 1337)

| Contract | Address |
|:---------|:--------|
| VaultProofNFT | `0xB345085fFa7b4b9E30d0fbB5A72a7819e9F4682e` |
| CollateralManager | `0x85e8a8CD75499d0d33c04aE28C18578FD6037402` |
| UNYUSD | `0x36017AFE0cb35BE2cC86058B0f84A2C2D47D08c6` |
| RWAAssetRegistry | `0x1B2D4b32160dD62b2205aeE10ad7fbC88e11884e` |
| ComplianceRegistry | `0x70De7e917afF3e553F9790e643ad6B1cbB464821` |
| ERC6551Registry | `0xb8da3489F2856BB3E9Dc1B2A816d6c12b8a6F000` |
| Vault6551Impl | `0x7b54ba40f2af3cb063a1d70e3F3e8DbE94bE0032` |

**Source:** `../unykorn-rwa-vault/deployment_addresses.json`

**Protection:** These addresses are immutable (no upgradeable proxies)

### 9.2 Audit Documents

Located in: `C:\Users\Kevan\Projects\Crypto\unykorn-rwa-vault\`

- `FULL_AUDIT.md` - Complete security assessment
- `NEXT_STEPS_RUNBOOK.md` - 30-day hardening plan
- `SYSTEM_STATUS.md` - Production readiness (62/100)
- `HEALTH_CHECK.sh` - Automated monitoring script

### 9.3 Network Parameters

- **Chain ID:** 1337 (Unykorn Mainnet)
- **Consensus:** QBFT (Proof of Authority)
- **Block Time:** 2 seconds
- **Epoch Length:** 30,000 blocks (~16.7 hours)
- **Gas Price:** 0 wei (free transactions)
- **Gas Limit:** 30,000,000 per block

### 9.4 Validator Requirements

**Minimum Specs (per validator):**
- 4 vCPU
- 8 GB RAM
- 100 GB SSD storage
- 1 Gbps network
- Ubuntu 20.04 LTS

**Recommended Specs:**
- 8 vCPU
- 16 GB RAM
- 500 GB SSD storage
- 10 Gbps network
- AWS EC2 c5.2xlarge or equivalent

### 9.5 Port Mapping

| Port | Protocol | Purpose |
|:-----|:---------|:--------|
| 8545 | HTTP | RPC (validator #1) |
| 8546 | WebSocket | RPC WS (validator #1) |
| 8547 | HTTP | RPC (validator #2) |
| 8548 | WebSocket | RPC WS (validator #2) |
| 30303 | TCP/UDP | P2P (validator #1) |
| 30304 | TCP/UDP | P2P (validator #2) |
| 9545 | HTTP | Metrics (Prometheus) |

**Firewall Rules:**
- P2P ports: Open to validator IPs only
- RPC ports: Closed (use Cloudflare Tunnel)
- Metrics: Localhost only (or Prometheus server)

### 9.6 Support Contacts

**For Infrastructure Issues:**
- Check logs: `docker logs unykorn-mainnet-validator1 -f`
- Run health check: `bash ../unykorn-rwa-vault/HEALTH_CHECK.sh`

**For Security Issues:**
- Review: `../unykorn-rwa-vault/FULL_AUDIT.md`
- Escalate: Contact external audit firm

**For Emergency Recovery:**
- Follow Section 7 of this document
- Restore from most recent backup

---

## 🎯 Summary

Your **Chain ID 1337 mainnet** is now:

✅ **Sealed** - Genesis and keys extracted from AWS and protected  
✅ **Isolated** - Windows devnets cannot impersonate mainnet  
✅ **Recoverable** - Complete backup and restore procedures  
✅ **Protected** - Cloudflare DDoS and rate limiting ready  
✅ **Documented** - Comprehensive operational runbook  

**Your mainnet is sovereign. Your mainnet is protected. Your mainnet is forever.**

---

**Document Version:** 1.0  
**Last Updated:** January 20, 2025  
**Next Review:** February 20, 2025
