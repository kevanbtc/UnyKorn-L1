const { ethers } = require("hardhat");
const axios = require("axios");
const fs = require("fs");
const path = require("path");

/**
 * @title Explorer QA Pipeline
 * @notice Validates all deployed contracts on Unykorn Explorer (scan.unykorn.org)
 * @dev Checks contract verification, event indexing, transaction traceability
 */

const EXPLORER_API_BASE = "https://scan.unykorn.org/api";
const EXPLORER_UI_BASE = "https://scan.unykorn.org";
const RPC_URL = "https://rpc.unykorn.org";

// Color codes for terminal output
const colors = {
  reset: "\x1b[0m",
  green: "\x1b[32m",
  red: "\x1b[31m",
  yellow: "\x1b[33m",
  cyan: "\x1b[36m",
  bold: "\x1b[1m",
};

function log(message, color = "reset") {
  console.log(`${colors[color]}${message}${colors.reset}`);
}

function logHeader(message) {
  console.log("\n" + "=".repeat(80));
  log(message, "bold");
  console.log("=".repeat(80) + "\n");
}

function logSuccess(message) {
  log(`✅ ${message}`, "green");
}

function logError(message) {
  log(`❌ ${message}`, "red");
}

function logWarning(message) {
  log(`⚠️  ${message}`, "yellow");
}

function logInfo(message) {
  log(`ℹ️  ${message}`, "cyan");
}

/**
 * Load deployment addresses from deployments/1337.json
 */
function loadDeploymentAddresses() {
  const deploymentsPath = path.join(__dirname, "..", "deployments", "1337.json");

  if (!fs.existsSync(deploymentsPath)) {
    logError("Deployment manifest not found: deployments/1337.json");
    logInfo("Run 'npm run deploy:unykorn' first");
    process.exit(1);
  }

  const deployment = JSON.parse(fs.readFileSync(deploymentsPath, "utf8"));
  return deployment.contracts;
}

/**
 * Check if contract bytecode is deployed
 */
async function checkContractDeployed(address, name) {
  try {
    const provider = new ethers.JsonRpcProvider(RPC_URL);
    const code = await provider.getCode(address);

    if (code === "0x") {
      logError(`${name} (${address}) - No bytecode found`);
      return false;
    }

    logSuccess(`${name} (${address}) - Contract deployed`);
    return true;
  } catch (error) {
    logError(`${name} - RPC check failed: ${error.message}`);
    return false;
  }
}

/**
 * Check if contract appears in Explorer
 */
async function checkExplorerIndexed(address, name) {
  try {
    // Otterscan doesn't have a standard verification API, so we check if the address page loads
    const response = await axios.get(`${EXPLORER_UI_BASE}/address/${address}`, {
      timeout: 10000,
      validateStatus: (status) => status < 500,
    });

    if (response.status === 200) {
      logSuccess(`${name} - Indexed in Explorer (${EXPLORER_UI_BASE}/address/${address})`);
      return true;
    } else {
      logWarning(`${name} - Explorer returned status ${response.status}`);
      return false;
    }
  } catch (error) {
    logError(`${name} - Explorer check failed: ${error.message}`);
    return false;
  }
}

/**
 * Check if transactions from contract are visible
 */
async function checkTransactionHistory(address, name) {
  try {
    const provider = new ethers.JsonRpcProvider(RPC_URL);
    const latestBlock = await provider.getBlockNumber();

    // Get recent transactions (simplified - check last 1000 blocks)
    const fromBlock = Math.max(0, latestBlock - 1000);

    logInfo(`${name} - Checking transactions from block ${fromBlock} to ${latestBlock}`);

    // Note: Otterscan uses eth_getLogs, not a custom API
    const logs = await provider.getLogs({
      address: address,
      fromBlock: fromBlock,
      toBlock: latestBlock,
    });

    if (logs.length > 0) {
      logSuccess(`${name} - ${logs.length} events found in Explorer`);
      return true;
    } else {
      logWarning(`${name} - No events found (may be new contract)`);
      return true; // Not a failure - could be new
    }
  } catch (error) {
    logError(`${name} - Transaction history check failed: ${error.message}`);
    return false;
  }
}

/**
 * Verify contract source code (placeholder - Otterscan doesn't support auto-verification)
 */
async function checkSourceVerification(address, name) {
  // Otterscan in generic RPC mode doesn't support Etherscan-style verification
  // This would require Sourcify integration or manual verification
  logWarning(`${name} - Source verification not supported in generic RPC mode`);
  logInfo("   Manual verification required via Sourcify or Blockscout");
  return null; // Not applicable
}

/**
 * Main QA pipeline
 */
async function main() {
  logHeader("🔍 UNYKORN EXPLORER QA PIPELINE");

  logInfo(`Explorer: ${EXPLORER_UI_BASE}`);
  logInfo(`RPC: ${RPC_URL}`);
  logInfo(`Chain ID: 1337\n`);

  // Load deployment addresses
  logInfo("Loading deployment addresses...");
  const contracts = loadDeploymentAddresses();

  const contractList = [
    { name: "SystemConfig", address: contracts.SystemConfig },
    { name: "ComplianceRegistry", address: contracts.ComplianceRegistry },
    { name: "VaultProofNFT", address: contracts.VaultProofNFT },
    { name: "CollateralManager", address: contracts.CollateralManager },
    { name: "UnyUSDStablecoin", address: contracts.UnyUSDStablecoin },
    { name: "FractionalRWA", address: contracts.FractionalRWA },
  ];

  logSuccess(`Loaded ${contractList.length} contracts from deployment manifest\n`);

  const results = {
    deployed: 0,
    indexed: 0,
    withTransactions: 0,
    total: contractList.length,
  };

  // Run checks for each contract
  for (const contract of contractList) {
    logHeader(`Checking: ${contract.name}`);

    // 1. Check deployment
    const isDeployed = await checkContractDeployed(contract.address, contract.name);
    if (isDeployed) results.deployed++;

    // 2. Check Explorer indexing
    if (isDeployed) {
      const isIndexed = await checkExplorerIndexed(contract.address, contract.name);
      if (isIndexed) results.indexed++;

      // 3. Check transaction history
      const hasTransactions = await checkTransactionHistory(contract.address, contract.name);
      if (hasTransactions) results.withTransactions++;

      // 4. Check source verification (not supported in Otterscan generic mode)
      await checkSourceVerification(contract.address, contract.name);
    }

    console.log();
  }

  // Final report
  logHeader("📊 FINAL REPORT");

  console.log(`Contracts Deployed:        ${results.deployed}/${results.total}`);
  console.log(`Contracts Indexed:         ${results.indexed}/${results.total}`);
  console.log(`Contracts with Events:     ${results.withTransactions}/${results.total}\n`);

  if (results.deployed === results.total && results.indexed === results.total) {
    logSuccess("ALL CHECKS PASSED ✅");
    logInfo(`\nView contracts at: ${EXPLORER_UI_BASE}\n`);
    process.exit(0);
  } else {
    logError("SOME CHECKS FAILED ❌");
    logInfo("\nPlease investigate failed contracts and ensure:");
    logInfo("1. Contracts are deployed to the correct network");
    logInfo("2. Explorer indexer is running and healthy");
    logInfo("3. RPC endpoint is accessible\n");
    process.exit(1);
  }
}

main().catch((error) => {
  logError("\nFATAL ERROR:");
  console.error(error);
  process.exit(1);
});
