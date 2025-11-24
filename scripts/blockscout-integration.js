/**
 * Blockscout Explorer Integration
 * 
 * Real-time contract verification, monitoring, and VS Code integration
 * for the Unykorn RWA Platform on Unykorn Mainnet.
 * 
 * Features:
 * - Automatic contract verification on Blockscout
 * - Real-time transaction monitoring
 * - Event streaming and filtering
 * - Gas analytics and optimization suggestions
 * - Health monitoring for deployed contracts
 * 
 * Usage:
 *   node scripts/blockscout-integration.js verify --contract SystemConfig
 *   node scripts/blockscout-integration.js monitor --events all
 *   node scripts/blockscout-integration.js analyze --gas
 */

const axios = require("axios");
const fs = require("fs");
const path = require("path");
require("dotenv").config();

// Configuration
const BLOCKSCOUT_URL = process.env.BLOCKSCOUT_URL || "https://explorer.unykorn.com";
const BLOCKSCOUT_API_KEY = process.env.BLOCKSCOUT_API_KEY || "";
const DEPLOYMENTS_FILE = path.join(__dirname, "../deployments/unykorn-mainnet.json");
const ABIS_DIR = path.join(__dirname, "../artifacts/contracts");

// Load deployment addresses
let deployments = {};
if (fs.existsSync(DEPLOYMENTS_FILE)) {
  deployments = JSON.parse(fs.readFileSync(DEPLOYMENTS_FILE, "utf8"));
} else {
  console.warn("⚠️  Deployments file not found. Run deployment first.");
}

/**
 * Verify contract source code on Blockscout
 */
async function verifyContract(contractName, contractAddress) {
  console.log(`\n🔍 Verifying ${contractName} on Blockscout...`);
  
  try {
    // Load contract ABI and source
    const artifactPath = path.join(ABIS_DIR, `${contractName}.sol`, `${contractName}.json`);
    if (!fs.existsSync(artifactPath)) {
      throw new Error(`Artifact not found: ${artifactPath}`);
    }
    
    const artifact = JSON.parse(fs.readFileSync(artifactPath, "utf8"));
    const sourceCode = artifact.metadata?.sources || {};
    
    // Prepare verification payload
    const payload = {
      addressHash: contractAddress,
      name: contractName,
      compilerVersion: artifact.metadata?.compiler?.version || "v0.8.28+commit.7893614a",
      optimization: true,
      optimizationRuns: 200,
      contractSourceCode: JSON.stringify(sourceCode),
      constructorArguments: "", // Will be populated if needed
      evmVersion: "paris",
      autodetectConstructorArguments: true
    };
    
    // Submit to Blockscout API
    const response = await axios.post(
      `${BLOCKSCOUT_URL}/api/v1/smart-contracts/verification`,
      payload,
      {
        headers: {
          "Content-Type": "application/json",
          "Authorization": `Bearer ${BLOCKSCOUT_API_KEY}`
        }
      }
    );
    
    if (response.data.status === "success" || response.data.message?.includes("already verified")) {
      console.log(`✅ ${contractName} verified successfully!`);
      console.log(`   View: ${BLOCKSCOUT_URL}/address/${contractAddress}`);
      return true;
    } else {
      console.error(`❌ Verification failed: ${response.data.message}`);
      return false;
    }
  } catch (error) {
    if (error.response?.data?.message?.includes("already verified")) {
      console.log(`✅ ${contractName} already verified`);
      return true;
    }
    console.error(`❌ Verification error:`, error.response?.data || error.message);
    return false;
  }
}

/**
 * Verify all deployed contracts
 */
async function verifyAll() {
  console.log("🚀 Starting batch verification...\n");
  
  const contracts = deployments.contracts || {};
  const results = [];
  
  for (const [name, address] of Object.entries(contracts)) {
    const success = await verifyContract(name, address);
    results.push({ name, address, success });
    
    // Rate limiting: wait 2 seconds between requests
    await new Promise(resolve => setTimeout(resolve, 2000));
  }
  
  // Summary
  console.log("\n📊 Verification Summary:");
  console.log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
  results.forEach(({ name, address, success }) => {
    const status = success ? "✅" : "❌";
    console.log(`${status} ${name.padEnd(25)} ${address}`);
  });
  
  const successCount = results.filter(r => r.success).length;
  console.log(`\nTotal: ${successCount}/${results.length} verified`);
}

/**
 * Monitor real-time events from deployed contracts
 */
async function monitorEvents(filterType = "all") {
  console.log(`\n👀 Monitoring events (filter: ${filterType})...`);
  console.log("Press Ctrl+C to stop\n");
  
  const contracts = deployments.contracts || {};
  let lastBlock = 0;
  
  // Get latest block
  try {
    const blockResponse = await axios.get(`${BLOCKSCOUT_URL}/api/v2/blocks/latest`);
    lastBlock = blockResponse.data.height || 0;
  } catch (error) {
    console.error("❌ Failed to fetch latest block:", error.message);
    return;
  }
  
  // Poll for new events every 5 seconds
  setInterval(async () => {
    try {
      for (const [name, address] of Object.entries(contracts)) {
        const logsResponse = await axios.get(`${BLOCKSCOUT_URL}/api/v2/addresses/${address}/logs`, {
          params: {
            from_block: lastBlock,
            to_block: "latest"
          }
        });
        
        const logs = logsResponse.data.items || [];
        
        logs.forEach(log => {
          const eventName = log.decoded?.method_id || "Unknown";
          
          // Filter events if needed
          if (filterType !== "all") {
            const keywords = filterType.toLowerCase().split(",");
            if (!keywords.some(kw => eventName.toLowerCase().includes(kw))) {
              return;
            }
          }
          
          console.log(`🔔 Event: ${eventName}`);
          console.log(`   Contract: ${name} (${address})`);
          console.log(`   Block: ${log.block_number}`);
          console.log(`   TxHash: ${log.transaction_hash}`);
          
          if (log.decoded?.parameters) {
            console.log("   Parameters:");
            log.decoded.parameters.forEach(param => {
              console.log(`     ${param.name}: ${param.value}`);
            });
          }
          console.log();
        });
        
        if (logs.length > 0) {
          lastBlock = Math.max(lastBlock, ...logs.map(l => l.block_number));
        }
      }
    } catch (error) {
      console.error("❌ Monitoring error:", error.message);
    }
  }, 5000);
}

/**
 * Analyze gas usage for recent transactions
 */
async function analyzeGas(limit = 100) {
  console.log(`\n⛽ Analyzing gas usage (last ${limit} transactions)...\n`);
  
  const contracts = deployments.contracts || {};
  const gasData = {};
  
  for (const [name, address] of Object.entries(contracts)) {
    try {
      const txResponse = await axios.get(`${BLOCKSCOUT_URL}/api/v2/addresses/${address}/transactions`, {
        params: { limit }
      });
      
      const transactions = txResponse.data.items || [];
      
      if (transactions.length === 0) {
        console.log(`ℹ️  ${name}: No transactions yet`);
        continue;
      }
      
      const gasCosts = transactions.map(tx => ({
        method: tx.method || "Unknown",
        gasUsed: parseInt(tx.gas_used) || 0,
        gasPrice: parseInt(tx.gas_price) || 0,
        cost: (parseInt(tx.gas_used) || 0) * (parseInt(tx.gas_price) || 0)
      }));
      
      const totalGas = gasCosts.reduce((sum, tx) => sum + tx.gasUsed, 0);
      const avgGas = totalGas / gasCosts.length;
      const maxGas = Math.max(...gasCosts.map(tx => tx.gasUsed));
      const minGas = Math.min(...gasCosts.map(tx => tx.gasUsed));
      
      gasData[name] = {
        address,
        txCount: transactions.length,
        totalGas,
        avgGas: Math.round(avgGas),
        maxGas,
        minGas,
        methods: {}
      };
      
      // Group by method
      gasCosts.forEach(tx => {
        if (!gasData[name].methods[tx.method]) {
          gasData[name].methods[tx.method] = {
            count: 0,
            totalGas: 0
          };
        }
        gasData[name].methods[tx.method].count++;
        gasData[name].methods[tx.method].totalGas += tx.gasUsed;
      });
      
      // Calculate averages per method
      for (const method in gasData[name].methods) {
        const methodData = gasData[name].methods[method];
        methodData.avgGas = Math.round(methodData.totalGas / methodData.count);
      }
      
    } catch (error) {
      console.error(`❌ Failed to analyze ${name}:`, error.message);
    }
  }
  
  // Display results
  console.log("📊 Gas Analysis Report:");
  console.log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
  
  for (const [name, data] of Object.entries(gasData)) {
    console.log(`\n📦 ${name}`);
    console.log(`   Address: ${data.address}`);
    console.log(`   Transactions: ${data.txCount}`);
    console.log(`   Total Gas: ${data.totalGas.toLocaleString()}`);
    console.log(`   Avg Gas: ${data.avgGas.toLocaleString()}`);
    console.log(`   Range: ${data.minGas.toLocaleString()} - ${data.maxGas.toLocaleString()}`);
    
    console.log("\n   Methods:");
    for (const [method, methodData] of Object.entries(data.methods)) {
      console.log(`     ${method.padEnd(30)} ${methodData.count}x calls, avg ${methodData.avgGas.toLocaleString()} gas`);
    }
    
    // Optimization suggestions
    console.log("\n   💡 Optimization Suggestions:");
    if (data.avgGas > 200000) {
      console.log("     ⚠️  High average gas usage. Consider:");
      console.log("       - Using storage packing");
      console.log("       - Batch operations where possible");
      console.log("       - Review SLOAD/SSTORE operations");
    } else if (data.avgGas > 100000) {
      console.log("     ℹ️  Moderate gas usage. Possible optimizations:");
      console.log("       - Cache storage reads");
      console.log("       - Use immutable variables");
    } else {
      console.log("     ✅ Gas usage is optimized");
    }
  }
  
  // Generate report file
  const reportPath = path.join(__dirname, "../reports/gas-analysis-report.json");
  fs.mkdirSync(path.dirname(reportPath), { recursive: true });
  fs.writeFileSync(reportPath, JSON.stringify(gasData, null, 2));
  console.log(`\n💾 Full report saved to: ${reportPath}`);
}

/**
 * Health check for deployed contracts
 */
async function healthCheck() {
  console.log("\n🏥 Running contract health checks...\n");
  
  const contracts = deployments.contracts || {};
  const healthResults = [];
  
  for (const [name, address] of Object.entries(contracts)) {
    try {
      // Check if contract exists
      const codeResponse = await axios.get(`${BLOCKSCOUT_URL}/api/v2/addresses/${address}`);
      const hasCode = codeResponse.data.is_contract === true;
      
      // Check verification status
      const verified = codeResponse.data.is_verified === true;
      
      // Check recent activity
      const txResponse = await axios.get(`${BLOCKSCOUT_URL}/api/v2/addresses/${address}/transactions`, {
        params: { limit: 10 }
      });
      const recentTxCount = txResponse.data.items?.length || 0;
      
      // Get balance
      const balance = codeResponse.data.coin_balance || "0";
      
      const health = {
        name,
        address,
        status: hasCode ? "✅ Active" : "❌ No Code",
        verified: verified ? "✅ Verified" : "⚠️  Not Verified",
        recentActivity: recentTxCount > 0 ? `✅ ${recentTxCount} txs` : "ℹ️  No recent activity",
        balance: `${(parseFloat(balance) / 1e18).toFixed(4)} ETH`
      };
      
      healthResults.push(health);
      
    } catch (error) {
      healthResults.push({
        name,
        address,
        status: "❌ Error",
        error: error.message
      });
    }
  }
  
  // Display results
  console.log("📊 Contract Health Report:");
  console.log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
  
  healthResults.forEach(result => {
    console.log(`\n📦 ${result.name}`);
    console.log(`   Address: ${result.address}`);
    console.log(`   Status: ${result.status}`);
    console.log(`   Verified: ${result.verified}`);
    console.log(`   Activity: ${result.recentActivity}`);
    console.log(`   Balance: ${result.balance}`);
    if (result.error) {
      console.log(`   Error: ${result.error}`);
    }
  });
  
  // Generate status badge
  const allHealthy = healthResults.every(r => r.status.includes("✅"));
  const badge = allHealthy ? "🟢 All Systems Operational" : "🟡 Some Issues Detected";
  console.log(`\n${badge}`);
}

/**
 * CLI Handler
 */
async function main() {
  const args = process.argv.slice(2);
  const command = args[0];
  
  if (!command) {
    console.log(`
Blockscout Integration - Unykorn RWA Platform

Usage:
  node scripts/blockscout-integration.js <command> [options]

Commands:
  verify [contract]     Verify contract(s) on Blockscout
  verify-all            Verify all deployed contracts
  monitor [filter]      Monitor real-time events (filter: all, liquidation, deposit, etc.)
  analyze-gas [limit]   Analyze gas usage (default: 100 transactions)
  health                Run contract health checks

Examples:
  node scripts/blockscout-integration.js verify-all
  node scripts/blockscout-integration.js monitor liquidation
  node scripts/blockscout-integration.js analyze-gas 200
  node scripts/blockscout-integration.js health
    `);
    return;
  }
  
  switch (command) {
    case "verify":
      if (args[1]) {
        const contractName = args[1];
        const address = deployments.contracts?.[contractName];
        if (!address) {
          console.error(`❌ Contract ${contractName} not found in deployments`);
          return;
        }
        await verifyContract(contractName, address);
      } else {
        console.error("❌ Please specify contract name");
      }
      break;
      
    case "verify-all":
      await verifyAll();
      break;
      
    case "monitor":
      await monitorEvents(args[1] || "all");
      break;
      
    case "analyze-gas":
      await analyzeGas(parseInt(args[1]) || 100);
      break;
      
    case "health":
      await healthCheck();
      break;
      
    default:
      console.error(`❌ Unknown command: ${command}`);
  }
}

// Run CLI
if (require.main === module) {
  main().catch(error => {
    console.error("❌ Fatal error:", error);
    process.exit(1);
  });
}

// Export functions for programmatic use
module.exports = {
  verifyContract,
  verifyAll,
  monitorEvents,
  analyzeGas,
  healthCheck
};
