const hre = require("hardhat");
const fs = require("fs");
const path = require("path");

/**
 * Master deployment orchestrator
 * Runs all deployment scripts in sequence
 * Persists deployed addresses to /deployments/(chainId).json
 */
async function main() {
  console.log("\n════════════════════════════════════════════════");
  console.log("🚀 UNYKORN RWA PROTOCOL - MASTER DEPLOYMENT");
  console.log("════════════════════════════════════════════════\n");

  const [deployer] = await hre.ethers.getSigners();
  const network = await hre.ethers.provider.getNetwork();
  const chainId = network.chainId.toString();

  console.log("📋 Deployment Configuration:");
  console.log("   Network:", hre.network.name);
  console.log("   Chain ID:", chainId);
  console.log("   Deployer:", deployer.address);
  console.log("   Balance:", hre.ethers.formatEther(await hre.ethers.provider.getBalance(deployer.address)), "ETH\n");

  // Initialize deployment state
  const deploymentPath = path.join(__dirname, "../../deployments", `${chainId}.json`);
  const deployment = {
    chainId,
    network: hre.network.name,
    deployer: deployer.address,
    timestamp: new Date().toISOString(),
    contracts: {},
    gasUsed: "0",
  };

  // Track total gas
  let totalGasUsed = 0n;

  // ============================================================================
  // STEP 1: Deploy SystemConfig
  // ============================================================================
  console.log("📦 [1/7] Deploying SystemConfig...");
  const SystemConfigScript = require("./01_deploy_SystemConfig");
  const systemConfigResult = await SystemConfigScript.deploy(deployer);
  deployment.contracts.SystemConfig = systemConfigResult;
  totalGasUsed += systemConfigResult.gasUsed;
  console.log("✅ SystemConfig deployed:", systemConfigResult.address, "\n");

  // ============================================================================
  // STEP 2: Deploy ComplianceRegistry
  // ============================================================================
  console.log("📦 [2/7] Deploying ComplianceRegistry...");
  const ComplianceRegistryScript = require("./02_deploy_ComplianceRegistry");
  const complianceResult = await ComplianceRegistryScript.deploy(deployer);
  deployment.contracts.ComplianceRegistry = complianceResult;
  totalGasUsed += complianceResult.gasUsed;
  console.log("✅ ComplianceRegistry deployed:", complianceResult.address, "\n");

  // ============================================================================
  // STEP 3: Deploy VaultProofNFT
  // ============================================================================
  console.log("📦 [3/7] Deploying VaultProofNFT...");
  const VaultProofNFTScript = require("./03_deploy_VaultProofNFT");
  const vaultNFTResult = await VaultProofNFTScript.deploy(deployer, complianceResult.address);
  deployment.contracts.VaultProofNFT = vaultNFTResult;
  totalGasUsed += vaultNFTResult.gasUsed;
  console.log("✅ VaultProofNFT deployed:", vaultNFTResult.address, "\n");

  // ============================================================================
  // STEP 4: Deploy UnyUSDStablecoin
  // ============================================================================
  console.log("📦 [4/7] Deploying UnyUSDStablecoin...");
  const StablecoinScript = require("./05_deploy_UnyUSDStablecoin");
  const stablecoinResult = await StablecoinScript.deploy(deployer, deployer.address); // Treasury = deployer
  deployment.contracts.UnyUSDStablecoin = stablecoinResult;
  totalGasUsed += stablecoinResult.gasUsed;
  console.log("✅ UnyUSDStablecoin deployed:", stablecoinResult.address, "\n");

  // ============================================================================
  // STEP 5: Deploy CollateralManager
  // ============================================================================
  console.log("📦 [5/7] Deploying CollateralManager...");
  const CollateralManagerScript = require("./04_deploy_CollateralManager");
  const collateralResult = await CollateralManagerScript.deploy(
    deployer,
    vaultNFTResult.address,
    complianceResult.address,
    stablecoinResult.address,
    deployer.address // Treasury
  );
  deployment.contracts.CollateralManager = collateralResult;
  totalGasUsed += collateralResult.gasUsed;
  console.log("✅ CollateralManager deployed:", collateralResult.address, "\n");

  // ============================================================================
  // STEP 6: Deploy FractionalRWA (example instance)
  // ============================================================================
  console.log("📦 [6/7] Deploying FractionalRWA (template)...");
  const FractionalRWAScript = require("./06_deploy_FractionalRWA");
  const fractionalResult = await FractionalRWAScript.deploy(
    deployer,
    vaultNFTResult.address,
    complianceResult.address
  );
  deployment.contracts.FractionalRWA = fractionalResult;
  totalGasUsed += fractionalResult.gasUsed;
  console.log("✅ FractionalRWA deployed:", fractionalResult.address, "\n");

  // ============================================================================
  // STEP 7: Wire SystemConfig
  // ============================================================================
  console.log("🔧 [7/7] Wiring SystemConfig...");
  const WireScript = require("./07_wire_SystemConfig");
  const wireGas = await WireScript.wire(
    systemConfigResult.address,
    vaultNFTResult.address,
    complianceResult.address,
    collateralResult.address,
    stablecoinResult.address,
    fractionalResult.address,
    deployer.address, // Oracle (placeholder)
    deployer.address, // Treasury
    deployer.address, // Notary (placeholder)
    deployer.address  // Liquidator (placeholder)
  );
  totalGasUsed += wireGas;
  console.log("✅ SystemConfig wired\n");

  // ============================================================================
  // Save deployment manifest
  // ============================================================================
  deployment.gasUsed = totalGasUsed.toString();
  deployment.gasUsedETH = hre.ethers.formatEther(totalGasUsed * 1000000000n); // Estimate at 1 Gwei

  fs.writeFileSync(deploymentPath, JSON.stringify(deployment, null, 2));

  console.log("════════════════════════════════════════════════");
  console.log("✅ DEPLOYMENT COMPLETE");
  console.log("════════════════════════════════════════════════");
  console.log("📁 Deployment manifest:", deploymentPath);
  console.log("⛽ Total gas used:", deployment.gasUsed);
  console.log("💰 Estimated cost:", deployment.gasUsedETH, "ETH (at 1 Gwei)\n");
  console.log("🎯 Next steps:");
  console.log("   1. Verify contracts on explorer");
  console.log("   2. Run simulation: npm run simulate:flow");
  console.log("   3. Run tests: npm test");
  console.log("════════════════════════════════════════════════\n");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error("❌ Deployment failed:", error);
    process.exit(1);
  });
