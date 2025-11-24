# EC2 Infrastructure Map - Unykorn Mainnet

## 🟢 UNYKORN L1 PRODUCTION FLEET

### Primary Validator Cluster
- **Name:** `unykorn-l1-validator-cluster` (rename from "UnyKorn L1")
- **Instance ID:** i-0e2a5f8e56fdaa318
- **Type:** t3.medium (2 vCPU, 4GB RAM)
- **IP:** 3.226.97.70
- **Elastic IP:** None (uses dynamic)
- **AZ:** us-east-1f
- **Security Group:** launch-wizard-2
- **SSH Key:** donkx-fastrun
- **Status:** ✅ Running (3/3 checks)
- **Role:** Primary validator cluster + sentry + RPC endpoint
- **Services:**
  - 4x Besu validator nodes (validator-0, validator-1, validator-2, validator-3)
  - 1x Besu sentry node (sentry-0)
  - RPC endpoint for Cloudflare tunnel → `rpc.unykorn.org`
- **Monthly Cost:** ~$60

### Metrics & Monitoring
- **Name:** `unykorn-metrics-0` (rename from "unykorn-metrics-node")
- **Instance ID:** i-03405016d426695d1
- **Type:** t3.micro (2 vCPU, 1GB RAM)
- **IP:** 3.236.13.177
- **AZ:** us-east-1f
- **Security Group:** launch-wizard-1
- **SSH Key:** Donkx
- **Status:** ✅ Running (3/3 checks)
- **Role:** Observability stack
- **Services:**
  - Prometheus
  - Grafana
  - node-exporter
  - Alert Manager
- **Monthly Cost:** ~$10

---

## 🔵 UNYKORN L1 EXPANSION / DR ASSETS

### Explorer + RPC Mirror Node (READY FOR ACTIVATION)
- **Name:** `unykorn-l1-explorer` (rename from "unykorn L1" / ex-donkx-xrpl-treasury)
- **Instance ID:** i-0a85c20a1e3eedc37
- **Type:** t3.large (2 vCPU, 8GB RAM)
- **IP:** 44.198.125.22
- **Elastic IP:** ✅ 44.198.125.22 (pre-attached)
- **AZ:** us-east-1a (different AZ = redundancy!)
- **Security Group:** ⚠️ donkx-xrpl-sg (NEEDS CHANGE to unykorn-l1-public-sg)
- **SSH Key:** donkx-prod
- **Status:** ⏸️ Stopped
- **Planned Role:** Public-facing explorer + read-only RPC
- **Planned Services:**
  - Besu full node (peered with validator cluster, no signing)
  - Blockscout explorer frontend + backend + postgres
  - TLD Dashboard (Next.js)
  - Nginx reverse proxy
- **DNS Targets:**
  - `scan.unykorn.org` → 44.198.125.22
  - `tld.scan.unykorn.org` → 44.198.125.22
  - `rpc2.unykorn.org` → 44.198.125.22 (read-only mirror)
- **Monthly Cost (when running):** ~$60
- **Strategic Value:**
  - ✅ AZ redundancy (us-east-1a vs us-east-1f)
  - ✅ Isolates public traffic from validators
  - ✅ 8GB RAM perfect for Blockscout postgres caching
  - ✅ Already has Elastic IP (no extra charge)

### Legacy Experiment Box (CLEANUP CANDIDATE)
- **Name:** `UnyKorn` 
- **Instance ID:** i-0f8f813273c4cf557
- **Type:** t3.micro
- **AZ:** us-east-1f
- **Status:** ⏸️ Stopped
- **Action Plan:**
  1. Start instance once
  2. Mount volume and extract any useful configs/scripts
  3. Create EBS snapshot for paranoia
  4. **TERMINATE** to reduce clutter
- **Estimated Savings:** $10/month (volume storage)

---

## 🟠 DONKX XRPL FLEET (SEPARATE PROJECT)

### Healthy Nodes
- **donkx-xrpl-core** (i-0819f8d3e7e5f3e66) - c5.xlarge - 54.158.163.67 - ✅ 3/3 checks
  - Role: Core XRPL validator
  
- **donkx-main-production** (i-010eb04a624e87396) - t3.xlarge - 52.20.217.200 - ✅ 3/3 checks
  - Role: Main DonkX orchestration/app server

### Degraded Nodes (NEEDS REPAIR)
- **donkx-xrpl-node-0** (i-0d580c6f2e1adc1d7) - t3.large - 44.204.242.213 - ⚠️ 2/3 checks
  - Issue: Likely corrupted rippled DB from earlier experiments
  - Action: Stop to save cost OR rebuild from clean ledger snapshot
  
- **donkx-xrpl-member-api** (i-045588b8f32b4d6f7) - t3.large - 3.226.62.234 - ⚠️ 2/3 checks
  - Issue: Service or container crash
  - Action: Pull logs, restart docker stack, fix service layer

---

## 📊 Cost Summary

### Current Monthly Burn (Running Instances Only)
| Instance | Type | Cost/mo | Status |
|----------|------|---------|--------|
| unykorn-l1-validator-cluster | t3.medium | $60 | Running |
| unykorn-metrics-0 | t3.micro | $10 | Running |
| donkx-xrpl-core | c5.xlarge | $125 | Running |
| donkx-main-production | t3.xlarge | $150 | Running |
| donkx-xrpl-node-0 | t3.large | $60 | Running |
| donkx-xrpl-member-api | t3.large | $60 | Running |
| **TOTAL (current)** | | **$465/mo** | |

### Optimized Layout (After Cleanup + Explorer Activation)
| Instance | Type | Cost/mo | Purpose |
|----------|------|---------|---------|
| unykorn-l1-validator-cluster | t3.medium | $60 | Validators only |
| unykorn-l1-explorer | t3.large | $60 | Explorer + RPC mirror |
| unykorn-metrics-0 | t3.micro | $10 | Monitoring |
| donkx-xrpl-core | c5.xlarge | $125 | XRPL core validator |
| donkx-main-production | t3.xlarge | $150 | DonkX app server |
| **TOTAL (Unykorn L1)** | | **$130/mo** | Production-grade |
| **TOTAL (with XRPL)** | | **$405/mo** | After stopping degraded nodes |
| **SAVINGS** | | **$60/mo** | Stop node-0 + member-api until repaired |

---

## 🎯 Recommended Action Plan

### Phase 1: Lock Down Canonical Names (5 minutes)
```bash
# Rename instances in AWS Console
aws ec2 create-tags --resources i-0e2a5f8e56fdaa318 \
  --tags Key=Name,Value=unykorn-l1-validator-cluster

aws ec2 create-tags --resources i-03405016d426695d1 \
  --tags Key=Name,Value=unykorn-metrics-0

aws ec2 create-tags --resources i-0a85c20a1e3eedc37 \
  --tags Key=Name,Value=unykorn-l1-explorer
```

### Phase 2: Activate Explorer Node (1 hour)
1. ✅ Create new security group `unykorn-l1-public-sg`
2. ✅ Attach to i-0a85c20a1e3eedc37
3. ✅ Start instance
4. ✅ Run `.\DEPLOY_TO_XRPL_TREASURY.ps1` (already written!)
5. ✅ Update DNS: `scan.unykorn.org` → 44.198.125.22
6. ✅ Verify explorer + dashboard live

### Phase 3: Clean Up Legacy Assets (30 minutes)
1. ✅ Start `UnyKorn` (i-0f8f813273c4cf557)
2. ✅ Extract any useful configs to git repo
3. ✅ Create EBS snapshot for paranoia
4. ✅ Terminate instance
5. ✅ Save $10/month

### Phase 4: XRPL Triage (separate work)
1. Check status check failures on node-0 + member-api
2. Pull logs from both
3. Decide: repair vs stop vs rebuild
4. Update this doc with final disposition

---

## 🔍 Explorer Integration

Once Phase 2 complete, add this to Blockscout's "Network Topology" page:

```yaml
Infrastructure Health:
  Consensus Layer:
    - unykorn-l1-validator-cluster (i-0e2a5f8e...): ✅ 4 validators + sentry
    - Location: us-east-1f
    - RPC: rpc.unykorn.org (via Cloudflare Tunnel)
  
  Application Layer:
    - unykorn-l1-explorer (i-0a85c20a...): ✅ Explorer + RPC mirror
    - Location: us-east-1a (AZ redundancy)
    - Services: scan.unykorn.org, tld.scan.unykorn.org, rpc2.unykorn.org
  
  Observability:
    - unykorn-metrics-0 (i-03405016...): ✅ Prometheus + Grafana
    - Location: us-east-1f
    - Dashboard: metrics.unykorn.org

XRPL Integration:
  - donkx-xrpl-core: ✅ Healthy
  - donkx-main-production: ✅ Healthy
  - Degraded nodes: 2 (under maintenance)
```

---

## 📝 Notes

- **AZ Strategy:** Validators in us-east-1f, explorer in us-east-1a = automatic redundancy
- **Security Groups:** Need to create `unykorn-l1-public-sg` separate from XRPL groups
- **Elastic IPs:** Only explorer has one (44.198.125.22), validators use Cloudflare Tunnel
- **SSH Keys:** Validators use `donkx-fastrun`, explorer uses `donkx-prod`
- **Cost Optimization:** Stopping XRPL degraded nodes saves $120/month until repaired

---

*Last Updated: 2025-11-24*  
*Maintained by: Kevan*  
*Source of Truth: This file, committed to unykorn-mainnet-1337 repo*
