# Integration Guide - Unykorn RWA Platform

**Version:** 1.0.0  
**Target Audience:** DApp Developers, Backend Engineers, DevOps  
**Last Updated:** November 24, 2025

---

## Table of Contents

1. [Quick Start](#quick-start)
2. [Environment Setup](#environment-setup)
3. [Contract Deployment](#contract-deployment)
4. [Frontend Integration](#frontend-integration)
5. [Backend Integration](#backend-integration)
6. [Testing & Simulation](#testing--simulation)
7. [Production Deployment](#production-deployment)
8. [Troubleshooting](#troubleshooting)

---

## Quick Start

### Prerequisites

- Node.js v18+ and npm/yarn
- Git
- MetaMask or compatible Web3 wallet
- Access to Unykorn Mainnet RPC: `http://3.226.97.70:8545`

### 5-Minute Setup

```bash
# Clone repository
git clone https://github.com/unykorn/mainnet-1337.git
cd unykorn-mainnet-1337

# Install dependencies
npm install

# Configure environment
cp .env.example .env
# Edit .env with your private keys

# Run tests
npx hardhat test

# Deploy to local devnet (for testing)
npx hardhat node
npx hardhat run scripts/deploy/00_setup.js --network localhost

# Deploy to Unykorn Mainnet
npx hardhat run scripts/deploy/00_setup.js --network unykorn
```

---

## Environment Setup

### Network Configuration

Add to `hardhat.config.js`:

```javascript
module.exports = {
  networks: {
    unykorn: {
      url: "http://3.226.97.70:8545",
      chainId: 1337,
      accounts: [process.env.DEPLOYER_PRIVATE_KEY],
      gasPrice: 1000000000, // 1 gwei
      timeout: 60000
    }
  },
  solidity: {
    version: "0.8.28",
    settings: {
      optimizer: {
        enabled: true,
        runs: 200
      },
      viaIR: true
    }
  }
};
```

### Environment Variables (`.env`)

```bash
# Required
DEPLOYER_PRIVATE_KEY=0x...
ADMIN_ADDRESS=0x...
MAINNET_RPC_URL=http://3.226.97.70:8545

# Optional
ETHERSCAN_API_KEY=your_key_here
BLOCKSCOUT_URL=https://explorer.unykorn.com
COMPLIANCE_OFFICER_KEY=0x...
NOTARY_KEY=0x...

# Monitoring
GRAFANA_API_KEY=your_key
PROMETHEUS_ENDPOINT=http://localhost:9090
ALERT_WEBHOOK_URL=https://hooks.slack.com/...
```

---

## Contract Deployment

### Automated Deployment (Recommended)

The platform includes sequential deployment scripts with automatic wiring:

```bash
# Deploy all contracts in order
npx hardhat run scripts/deploy/00_setup.js --network unykorn
npx hardhat run scripts/deploy/01_deploy_SystemConfig.js --network unykorn
npx hardhat run scripts/deploy/02_deploy_ComplianceRegistry.js --network unykorn
npx hardhat run scripts/deploy/03_deploy_VaultProofNFT.js --network unykorn
npx hardhat run scripts/deploy/04_deploy_CollateralManager.js --network unykorn
npx hardhat run scripts/deploy/05_deploy_UnyUSDStablecoin.js --network unykorn
npx hardhat run scripts/deploy/06_deploy_FractionalRWA.js --network unykorn
npx hardhat run scripts/deploy/07_wire_SystemConfig.js --network unykorn
```

Or use the master script:

```bash
npm run deploy:mainnet
```

### Deployment Output

Addresses are saved to `deployments/unykorn-mainnet.json`:

```json
{
  "chainId": 1337,
  "network": "unykorn-mainnet",
  "deployedAt": "2025-11-24T12:00:00Z",
  "contracts": {
    "SystemConfig": "0x...",
    "ComplianceRegistry": "0x...",
    "VaultProofNFT": "0x...",
    "CollateralManager": "0x...",
    "UnyUSDStablecoin": "0x...",
    "FractionalRWA": "0x..."
  }
}
```

### Manual Deployment (Advanced)

```javascript
const { ethers } = require("hardhat");

async function deploy() {
  const [deployer] = await ethers.getSigners();
  
  // Deploy SystemConfig
  const SystemConfig = await ethers.getContractFactory("SystemConfig");
  const systemConfig = await SystemConfig.deploy(deployer.address);
  await systemConfig.waitForDeployment();
  
  console.log("SystemConfig:", await systemConfig.getAddress());
  
  // Continue with other contracts...
}

deploy();
```

---

## Frontend Integration

### React + ethers.js Example

#### 1. Setup Provider and Contracts

```javascript
// src/contracts/unykorn.js
import { ethers } from "ethers";
import deployments from "../deployments/unykorn-mainnet.json";
import VaultNFT_ABI from "../abis/VaultProofNFT.json";
import CollateralManager_ABI from "../abis/CollateralManager.json";

export const getProvider = () => {
  return new ethers.JsonRpcProvider("http://3.226.97.70:8545");
};

export const getContracts = (signer) => {
  return {
    vaultNFT: new ethers.Contract(
      deployments.contracts.VaultProofNFT,
      VaultNFT_ABI,
      signer
    ),
    collateralManager: new ethers.Contract(
      deployments.contracts.CollateralManager,
      CollateralManager_ABI,
      signer
    ),
    // Add other contracts...
  };
};
```

#### 2. React Hook for Wallet Connection

```javascript
// src/hooks/useUnykorn.js
import { useState, useEffect } from "react";
import { ethers } from "ethers";
import { getContracts } from "../contracts/unykorn";

export const useUnykorn = () => {
  const [account, setAccount] = useState(null);
  const [contracts, setContracts] = useState(null);
  const [isCompliant, setIsCompliant] = useState(false);

  const connect = async () => {
    if (!window.ethereum) {
      alert("Please install MetaMask!");
      return;
    }

    try {
      // Request account access
      await window.ethereum.request({ method: "eth_requestAccounts" });
      
      // Switch to Unykorn Mainnet
      await window.ethereum.request({
        method: "wallet_addEthereumChain",
        params: [{
          chainId: "0x539", // 1337 in hex
          chainName: "Unykorn Mainnet",
          rpcUrls: ["http://3.226.97.70:8545"],
          nativeCurrency: {
            name: "Ethereum",
            symbol: "ETH",
            decimals: 18
          },
          blockExplorerUrls: ["https://explorer.unykorn.com"]
        }]
      });

      const provider = new ethers.BrowserProvider(window.ethereum);
      const signer = await provider.getSigner();
      const address = await signer.getAddress();
      
      setAccount(address);
      
      const contractInstances = getContracts(signer);
      setContracts(contractInstances);

      // Check compliance status
      const complianceStatus = await contractInstances.complianceRegistry.isCompliant(address);
      setIsCompliant(complianceStatus);

    } catch (error) {
      console.error("Connection error:", error);
    }
  };

  return { account, contracts, isCompliant, connect };
};
```

#### 3. Deposit Collateral Component

```javascript
// src/components/DepositCollateral.jsx
import React, { useState } from "react";
import { useUnykorn } from "../hooks/useUnykorn";

export const DepositCollateral = () => {
  const { contracts, isCompliant } = useUnykorn();
  const [tokenId, setTokenId] = useState("");
  const [loading, setLoading] = useState(false);

  const handleDeposit = async () => {
    if (!contracts || !isCompliant) {
      alert("Please connect wallet and complete KYC");
      return;
    }

    setLoading(true);
    try {
      // Approve NFT transfer
      const approveTx = await contracts.vaultNFT.approve(
        await contracts.collateralManager.getAddress(),
        tokenId
      );
      await approveTx.wait();

      // Deposit collateral
      const depositTx = await contracts.collateralManager.depositCollateral(tokenId);
      await depositTx.wait();

      alert("Collateral deposited successfully!");
    } catch (error) {
      console.error("Deposit failed:", error);
      alert("Deposit failed: " + error.message);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="deposit-form">
      <h2>Deposit Collateral</h2>
      <input
        type="number"
        placeholder="Vault NFT Token ID"
        value={tokenId}
        onChange={(e) => setTokenId(e.target.value)}
      />
      <button onClick={handleDeposit} disabled={loading || !isCompliant}>
        {loading ? "Processing..." : "Deposit"}
      </button>
      {!isCompliant && <p className="warning">⚠️ KYC required</p>}
    </div>
  );
};
```

#### 4. Event Monitoring

```javascript
// src/hooks/useCollateralEvents.js
import { useEffect, useState } from "react";

export const useCollateralEvents = (contracts, account) => {
  const [deposits, setDeposits] = useState([]);

  useEffect(() => {
    if (!contracts?.collateralManager || !account) return;

    const filter = contracts.collateralManager.filters.CollateralDeposited(account);
    
    // Historical events
    contracts.collateralManager.queryFilter(filter).then((events) => {
      const depositData = events.map((e) => ({
        tokenId: e.args.tokenId.toString(),
        valuationUSD: ethers.formatEther(e.args.valuationUSD),
        timestamp: e.blockNumber
      }));
      setDeposits(depositData);
    });

    // Live events
    contracts.collateralManager.on(filter, (user, tokenId, valuationUSD, event) => {
      setDeposits((prev) => [
        ...prev,
        {
          tokenId: tokenId.toString(),
          valuationUSD: ethers.formatEther(valuationUSD),
          timestamp: event.blockNumber
        }
      ]);
    });

    return () => {
      contracts.collateralManager.removeAllListeners(filter);
    };
  }, [contracts, account]);

  return deposits;
};
```

---

## Backend Integration

### Node.js API Server Example

```javascript
// server.js
const express = require("express");
const { ethers } = require("ethers");
const deployments = require("./deployments/unykorn-mainnet.json");

const app = express();
app.use(express.json());

// Initialize provider
const provider = new ethers.JsonRpcProvider("http://3.226.97.70:8545");
const wallet = new ethers.Wallet(process.env.SERVER_PRIVATE_KEY, provider);

// Load contracts
const contracts = {
  vaultNFT: new ethers.Contract(
    deployments.contracts.VaultProofNFT,
    require("./abis/VaultProofNFT.json"),
    wallet
  ),
  collateralManager: new ethers.Contract(
    deployments.contracts.CollateralManager,
    require("./abis/CollateralManager.json"),
    wallet
  )
};

// API: Get user's health factor
app.get("/api/health/:address", async (req, res) => {
  try {
    const healthFactor = await contracts.collateralManager.getHealthFactor(req.params.address);
    res.json({
      address: req.params.address,
      healthFactor: ethers.formatUnits(healthFactor, 18),
      safe: healthFactor >= ethers.parseUnits("1.2", 18)
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// API: Get vault NFT details
app.get("/api/vault/:tokenId", async (req, res) => {
  try {
    const details = await contracts.vaultNFT.getAssetDetails(req.params.tokenId);
    res.json({
      tokenId: req.params.tokenId,
      proofCID: details[0],
      valuationUSD: ethers.formatEther(details[1]),
      jurisdiction: details[2],
      mintedAt: new Date(Number(details[3]) * 1000).toISOString()
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// API: Monitor liquidations
app.get("/api/liquidations/recent", async (req, res) => {
  try {
    const filter = contracts.collateralManager.filters.Liquidated();
    const events = await contracts.collateralManager.queryFilter(filter, -1000); // Last 1000 blocks
    
    const liquidations = events.map((e) => ({
      user: e.args.user,
      liquidator: e.args.liquidator,
      collateralSeized: ethers.formatEther(e.args.collateralSeized),
      blockNumber: e.blockNumber
    }));
    
    res.json(liquidations);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.listen(3000, () => {
  console.log("Unykorn API running on port 3000");
});
```

### Python Backend Example (Flask + web3.py)

```python
from flask import Flask, jsonify, request
from web3 import Web3
import json

app = Flask(__name__)

# Connect to Unykorn Mainnet
w3 = Web3(Web3.HTTPProvider("http://3.226.97.70:8545"))

# Load contracts
with open("deployments/unykorn-mainnet.json") as f:
    deployments = json.load(f)

with open("abis/CollateralManager.json") as f:
    collateral_abi = json.load(f)

collateral_manager = w3.eth.contract(
    address=deployments["contracts"]["CollateralManager"],
    abi=collateral_abi
)

@app.route("/api/health/<address>")
def get_health(address):
    try:
        health_factor = collateral_manager.functions.getHealthFactor(address).call()
        return jsonify({
            "address": address,
            "healthFactor": health_factor / 10**18,
            "safe": health_factor >= 1.2 * 10**18
        })
    except Exception as e:
        return jsonify({"error": str(e)}), 500

if __name__ == "__main__":
    app.run(port=3000)
```

---

## Testing & Simulation

### Running Test Suite

```bash
# Run all tests
npx hardhat test

# Run specific test file
npx hardhat test test/rwa/vault_nft.spec.js

# Run with gas reporting
REPORT_GAS=true npx hardhat test

# Run with coverage
npx hardhat coverage
```

### Simulation Scripts

The platform includes three simulation scripts for end-to-end testing:

#### 1. RWA Flow Simulation

```bash
npx hardhat run scripts/simulate/simulate_rwa_flow.js --network localhost
```

Simulates:
- Asset minting (VaultProofNFT)
- Compliance verification
- Collateral deposit
- Fractionalization
- Share trading

#### 2. Stablecoin Cycle Simulation

```bash
npx hardhat run scripts/simulate/simulate_stablecoin_cycle.js --network localhost
```

Simulates:
- Collateral deposit
- unyUSD minting
- Trading/transfers
- Debt repayment
- Collateral withdrawal

#### 3. Liquidation Simulation

```bash
npx hardhat run scripts/simulate/simulate_liquidation.js --network localhost
```

Simulates:
- Healthy position setup
- Price decline (valuation update)
- Health factor degradation
- Liquidation trigger
- Liquidator rewards

---

## Production Deployment

### Pre-Deployment Checklist

- [ ] All tests passing (`npx hardhat test`)
- [ ] Security audit completed (Slither, Mythril)
- [ ] Gas optimization reviewed
- [ ] Admin/Notary keys secured (hardware wallet or HSM)
- [ ] Monitoring/alerting configured
- [ ] Backup RPC endpoints configured
- [ ] Emergency pause procedures documented

### Deployment Command

```bash
# Deploy to Unykorn Mainnet
./deploy.sh mainnet

# Or step-by-step:
npx hardhat run scripts/deploy/00_setup.js --network unykorn
# ... (run all deploy scripts)
npx hardhat run scripts/deploy/07_wire_SystemConfig.js --network unykorn
```

### Post-Deployment

1. **Verify Contracts on Block Explorer:**
   ```bash
   npx hardhat verify --network unykorn DEPLOYED_ADDRESS
   ```

2. **Test on Mainnet (small amounts):**
   ```bash
   npx hardhat run scripts/test_mainnet_integration.js --network unykorn
   ```

3. **Configure Monitoring:**
   - Set up Prometheus scraping
   - Configure Grafana dashboards
   - Enable Slack/Discord alerts

4. **Update Frontend:**
   ```bash
   cp deployments/unykorn-mainnet.json frontend/src/deployments/
   ```

---

## Troubleshooting

### Common Issues

#### 1. "Nonce too low" Error

```bash
# Reset nonce
npx hardhat clean
# Or manually specify nonce in transaction
tx = await contract.method({ nonce: correctNonce })
```

#### 2. "Gas estimation failed"

Check:
- Contract paused?
- User compliance status
- Sufficient ETH balance
- Correct function parameters

#### 3. MetaMask Connection Issues

```javascript
// Force reconnection
if (window.ethereum) {
  await window.ethereum.request({
    method: "wallet_requestPermissions",
    params: [{ eth_accounts: {} }]
  });
}
```

#### 4. RPC Timeout

Configure longer timeouts in `hardhat.config.js`:

```javascript
networks: {
  unykorn: {
    timeout: 120000, // 2 minutes
    httpHeaders: {
      "Keep-Alive": "timeout=60"
    }
  }
}
```

### Debug Mode

Enable verbose logging:

```bash
DEBUG=* npx hardhat run script.js --network unykorn
```

### Support Channels

- **Discord:** `#dev-support` channel
- **GitHub Issues:** [Report bugs](https://github.com/unykorn/mainnet-1337/issues)
- **Email:** dev-support@unykorn.com

---

## Next Steps

1. Review [API Reference](./API_REFERENCE.md) for detailed function documentation
2. Check [Security Audit Report](./SECURITY_AUDIT.md) before mainnet deployment
3. Configure [Monitoring & Alerts](./MONITORING_GUIDE.md)
4. Set up [CI/CD Pipeline](./.github/workflows/deploy.yml)

---

*Last updated: November 24, 2025*
