# Unykorn Mainnet Monitoring System

Production-grade monitoring infrastructure for Unykorn RWA Platform using Prometheus, Grafana, and Alertmanager.

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     Monitoring Stack                         │
├─────────────────────────────────────────────────────────────┤
│                                                               │
│  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐  │
│  │  Prometheus  │◄───┤ Alertmanager │───►│   Grafana    │  │
│  │   :9090      │    │    :9093     │    │    :3000     │  │
│  └──────┬───────┘    └──────────────┘    └──────────────┘  │
│         │                                                     │
│         │ Scrapes metrics from:                              │
│         ├─► Unykorn RPC Node (3.226.97.70:8545)             │
│         ├─► Blockscout Explorer (:4000/metrics)             │
│         ├─► Node Exporter (system metrics)                  │
│         ├─► Contract Health Exporter (:9200)                │
│         ├─► Ethereum JSON-RPC Exporter (:9368)              │
│         └─► Self-monitoring                                  │
└─────────────────────────────────────────────────────────────┘
```

## 📊 Metrics Collected

### Blockchain Metrics
- **Block Production**: Height, time, production rate
- **Network Health**: RPC latency, peer count, sync status
- **Gas Metrics**: Price trends, usage patterns

### Smart Contract Metrics
- **State Variables**: TVL, collateral ratios, supply caps
- **Events**: Transfers, mints, burns, liquidations
- **Performance**: Gas usage per contract, transaction success rates

### System Metrics
- **CPU**: Usage, load average
- **Memory**: Available, used, swap
- **Disk**: Space, I/O operations
- **Network**: Bandwidth, connections

### Business Metrics
- **User Activity**: Transaction volume, active addresses
- **Stablecoin Operations**: Minting, burning, circulation
- **RWA Operations**: Tokenizations, liquidations, compliance events

## 🚀 Quick Start

### Prerequisites
- Docker and Docker Compose installed
- Unykorn Mainnet RPC access (http://3.226.97.70:8545)
- Blockscout Explorer running (optional)

### 1. Configure Alertmanager

Edit `alertmanager.yml` to set up notification channels:

```yaml
global:
  slack_api_url: 'YOUR_SLACK_WEBHOOK_URL'  # Replace with your webhook

# Uncomment and configure PagerDuty/Email as needed
```

### 2. Start Monitoring Stack

```bash
cd monitoring
docker-compose up -d
```

### 3. Verify Services

```bash
# Check all containers are running
docker-compose ps

# Expected output:
# NAME                      STATUS              PORTS
# unykorn-prometheus        Up                  0.0.0.0:9090->9090/tcp
# unykorn-grafana          Up                  0.0.0.0:3000->3000/tcp
# unykorn-alertmanager     Up                  0.0.0.0:9093->9093/tcp
# unykorn-node-exporter    Up                  0.0.0.0:9100->9100/tcp
```

### 4. Access Dashboards

- **Grafana**: http://localhost:3000 (admin/admin)
- **Prometheus**: http://localhost:9090
- **Alertmanager**: http://localhost:9093

## 📈 Grafana Setup

### Import Dashboard

1. Login to Grafana (http://localhost:3000)
2. Navigate to **Dashboards → Import**
3. Upload `grafana-dashboard.json`
4. Dashboard "Unykorn RWA Platform" will be available

### Dashboard Panels

1. **Current Block Height** - Latest block number
2. **Block Time** - Average block production time (5m window)
3. **Gas Price** - Current gas price in Gwei
4. **Total Value Locked** - TVL in USD
5. **Block Production Rate** - Blocks per minute
6. **Transaction Volume** - Transactions per second
7. **Contract Events by Type** - Event distribution
8. **Gas Usage by Contract** - Per-contract gas consumption
9. **Contract Health Status** - Real-time health checks
10. **Transaction Success Rate** - Percentage breakdown
11. **Collateral Ratio** - With liquidation thresholds
12. **Stablecoin Supply vs Cap** - Supply monitoring
13. **Recent Contract Events** - Live event logs

## 🚨 Alert Rules

### Critical Alerts (🔴)
- **BlockProductionStopped**: No blocks for 5 minutes
- **ContractPaused**: Critical contract paused
- **LowCollateralRatio**: Below 1.2 (liquidation risk)
- **DiskSpaceLow**: Less than 15% free space

### Warning Alerts (🟡)
- **HighBlockTime**: Block time >15 seconds
- **HighGasUsage**: Transaction using >8M gas
- **HighCPUUsage**: CPU >80% for 5 minutes
- **TVLDropped**: 20% drop in 1 hour

### Info Alerts (ℹ️)
- **NoUserActivity**: No transactions for 2 hours
- **SupplyCapNearLimit**: Supply >90% of cap

**Full list**: 23 alert rules across 5 categories (blockchain, contracts, security, system, business)

## 🔧 Configuration Files

### prometheus.yml
- Scrape jobs for RPC, Blockscout, contracts, system metrics
- 15-second scrape interval
- Alert rules integration

### alerts.yml
- 23 alert rules with severity levels
- Runbook URLs for incident response
- Grouped by: blockchain, contracts, security, system, business

### alertmanager.yml
- Notification routing (Slack, PagerDuty, Email)
- Alert grouping and inhibition rules
- Configurable for different severity levels

### grafana-dashboard.json
- Complete dashboard definition
- 13 visualization panels
- 30-second auto-refresh

## 📝 Maintenance

### View Logs

```bash
# All services
docker-compose logs -f

# Specific service
docker-compose logs -f prometheus
docker-compose logs -f grafana
docker-compose logs -f alertmanager
```

### Restart Services

```bash
# Restart all
docker-compose restart

# Restart specific service
docker-compose restart prometheus
```

### Update Configuration

After editing config files:

```bash
# Reload Prometheus config (no restart needed)
curl -X POST http://localhost:9090/-/reload

# Restart Grafana/Alertmanager
docker-compose restart grafana alertmanager
```

### Backup Data

```bash
# Backup Prometheus data
docker run --rm -v monitoring_prometheus-data:/data -v $(pwd):/backup alpine tar czf /backup/prometheus-backup.tar.gz /data

# Backup Grafana data
docker run --rm -v monitoring_grafana-data:/data -v $(pwd):/backup alpine tar czf /backup/grafana-backup.tar.gz /data
```

## 🔒 Security Considerations

1. **Change Default Passwords**: Update Grafana admin password immediately
2. **Enable Authentication**: Configure Grafana OAuth/LDAP for production
3. **Firewall Rules**: Restrict access to monitoring ports (9090, 3000, 9093)
4. **TLS/SSL**: Use reverse proxy (nginx/Caddy) with SSL certificates
5. **Alert Channels**: Use secure webhook URLs, rotate credentials regularly

## 🌐 Production Deployment

### Recommended Setup

```yaml
# Production checklist:
✓ Use secrets management (Docker secrets, Vault)
✓ Enable Grafana authentication (OAuth2/SAML)
✓ Configure TLS for all endpoints
✓ Set up log aggregation (ELK, Loki)
✓ Implement retention policies (Prometheus: 30d, Grafana: 90d)
✓ Configure backup automation (daily snapshots)
✓ Set up monitoring for monitoring (meta-monitoring)
✓ Document incident response procedures
```

### Scaling Considerations

- **High Availability**: Run multiple Prometheus instances with federation
- **Long-term Storage**: Use Thanos or Cortex for historical data
- **Load Balancing**: Use nginx for Grafana if serving multiple users
- **Resource Limits**: Set Docker memory/CPU limits in production

## 📚 Resources

- **Prometheus Docs**: https://prometheus.io/docs/
- **Grafana Docs**: https://grafana.com/docs/
- **Alertmanager Docs**: https://prometheus.io/docs/alerting/latest/alertmanager/
- **Node Exporter**: https://github.com/prometheus/node_exporter

## 🆘 Troubleshooting

### Prometheus Not Scraping

```bash
# Check targets
curl http://localhost:9090/api/v1/targets

# Verify RPC connectivity
curl -X POST -H "Content-Type: application/json" --data '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' http://3.226.97.70:8545
```

### Grafana Dashboard Empty

1. Verify Prometheus datasource: **Configuration → Data Sources**
2. Check Prometheus is receiving metrics: http://localhost:9090/graph
3. Verify time range in dashboard (top-right corner)

### Alerts Not Firing

```bash
# Check alert rules are loaded
curl http://localhost:9090/api/v1/rules

# Verify Alertmanager connectivity
curl http://localhost:9093/api/v1/status

# Check alert routing
curl http://localhost:9093/api/v1/alerts
```

## 📞 Support

For issues related to:
- **Blockchain metrics**: Check Unykorn RPC node status
- **Contract metrics**: Verify contract deployments and events
- **System metrics**: Check Node Exporter is running
- **Dashboard issues**: Review Grafana logs

---

**Version**: 1.0.0  
**Last Updated**: 2025-01-24  
**Maintainer**: Unykorn DevOps Team
