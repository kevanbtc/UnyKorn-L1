const { ethers } = require("hardhat");
const axios = require("axios");
const fs = require("fs");
const path = require("path");

/**
 * @title Explorer Console Monitor
 * @notice Real-time monitoring of Unykorn Explorer for deployed contracts
 * @dev Continuously polls Explorer and displays contract activity in VS Code terminal
 */

const EXPLORER_UI_BASE = "https://scan.unykorn.org";
const RPC_URL = "https://rpc.unykorn.org";
const POLL_INTERVAL = 15000; // 15 seconds (matches block time)

// Color codes
const colors = {
  reset: "\x1b[0m",
  green: "\x1b[32m",
  red: "\x1b[31m",
  yellow: "\x1b[33m",
  cyan: "\x1b[36m",
  magenta: "\x1b[35m",
  bold: "\x1b[1m",
  dim: "\x1b[2m",
};

function log(message, color = "reset") {
  const timestamp = new Date().toISOString().substring(11, 19);
  console.log(`${colors.dim}[${timestamp}]${colors.reset} ${colors[color]}${message}${colors.reset}`);
}

function clearScreen() {
  console.clear();
}

function logHeader() {
  console.log("\n" + "═".repeat(80));
  log("🔍 UNYKORN EXPLORER - LIVE MONITOR", "bold");
  console.log("═".repeat(80));
  log(`Explorer: ${EXPLORER_UI_BASE}`, "cyan");
  log(`RPC: ${RPC_URL}`, "cyan");
  log(`Polling every ${POLL_INTERVAL / 1000}s`, "cyan");
  console.log("═".repeat(80) + "\n");
}

/**
 * Load deployment addresses
 */
function loadContracts() {
  try {
    const deploymentsPath = path.join(__dirname, "..", "deployments", "1337.json");
    if (!fs.existsSync(deploymentsPath)) {
      log("⚠️  No deployment manifest found - run 'npm run deploy:unykorn' first", "yellow");
      return {};
    }

    const deployment = JSON.parse(fs.readFileSync(deploymentsPath, "utf8"));
    return deployment.contracts;
  } catch (error) {
    log(`❌ Failed to load contracts: ${error.message}`, "red");
    return {};
  }
}

/**
 * Get current block number
 */
async function getCurrentBlock(provider) {
  try {
    return await provider.getBlockNumber();
  } catch (error) {
    log(`❌ RPC error: ${error.message}`, "red");
    return null;
  }
}

/**
 * Get recent events for a contract
 */
async function getRecentEvents(provider, address, fromBlock, toBlock) {
  try {
    const logs = await provider.getLogs({
      address: address,
      fromBlock: fromBlock,
      toBlock: toBlock,
    });
    return logs;
  } catch (error) {
    return [];
  }
}

/**
 * Monitor contracts
 */
async function monitorContracts() {
  const provider = new ethers.JsonRpcProvider(RPC_URL);
  const contracts = loadContracts();

  if (Object.keys(contracts).length === 0) {
    log("No contracts to monitor", "yellow");
    return;
  }

  let lastBlock = await getCurrentBlock(provider);
  if (!lastBlock) {
    log("Cannot retrieve block number", "red");
    return;
  }

  const contractList = Object.entries(contracts).map(([name, address]) => ({
    name,
    address,
    eventCount: 0,
  }));

  // Main monitoring loop
  while (true) {
    clearScreen();
    logHeader();

    const currentBlock = await getCurrentBlock(provider);

    if (currentBlock && currentBlock > lastBlock) {
      log(`📦 New blocks: ${lastBlock} → ${currentBlock} (+${currentBlock - lastBlock})`, "green");

      // Check each contract for new events
      for (const contract of contractList) {
        const events = await getRecentEvents(provider, contract.address, lastBlock + 1, currentBlock);

        if (events.length > 0) {
          contract.eventCount += events.length;
          log(
            `   🔔 ${contract.name}: ${events.length} new events (Total: ${contract.eventCount})`,
            "cyan"
          );
        }
      }

      lastBlock = currentBlock;
    } else if (currentBlock === lastBlock) {
      log(`⏸️  Waiting for new block (current: ${currentBlock})`, "dim");
    }

    console.log();
    log("📊 CONTRACT STATUS:", "bold");
    console.log();

    // Display contract table
    for (const contract of contractList) {
      const shortAddr = `${contract.address.substring(0, 6)}...${contract.address.substring(38)}`;
      const explorerLink = `${EXPLORER_UI_BASE}/address/${contract.address}`;

      console.log(`   ${contract.name.padEnd(25)} ${shortAddr.padEnd(15)} Events: ${contract.eventCount}`);
      log(`   ${explorerLink}`, "dim");
    }

    console.log("\n" + "─".repeat(80));
    log("Press Ctrl+C to stop monitoring", "dim");
    console.log();

    // Wait before next poll
    await new Promise((resolve) => setTimeout(resolve, POLL_INTERVAL));
  }
}

/**
 * Main function
 */
async function main() {
  log("🚀 Starting Explorer Monitor...", "green");

  // Verify RPC connectivity
  try {
    const provider = new ethers.JsonRpcProvider(RPC_URL);
    const network = await provider.getNetwork();
    log(`✅ Connected to Chain ID ${network.chainId}`, "green");
  } catch (error) {
    log(`❌ Cannot connect to RPC: ${error.message}`, "red");
    process.exit(1);
  }

  // Start monitoring
  await monitorContracts();
}

// Handle Ctrl+C gracefully
process.on("SIGINT", () => {
  console.log("\n");
  log("👋 Explorer monitor stopped", "yellow");
  process.exit(0);
});

main().catch((error) => {
  log(`❌ Fatal error: ${error.message}`, "red");
  process.exit(1);
});
