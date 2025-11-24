const hre = require("hardhat");
const fs = require("fs");
const path = require("path");

/**
 * Deploy WORLDLINE™ Settlement Infrastructure
 * 
 * Deploys:
 * 1. PolicyEngine - Machine-readable policy constraint engine
 * 2. LiquidityRouter - Optimal path selection across rails
 * 3. Worldline - Main settlement orchestrator
 * 
 * OptimaGlobal.ai - Powered by Optima Global Financial and Optima International
 * Built on Unykorn L1 Infrastructure (ChainID 1337)
 */

async function main() {
  console.log("🌐 Deploying WORLDLINE™ Settlement Infrastructure to Unykorn L1...\n");

  const [deployer] = await hre.ethers.getSigners();
  console.log("Deploying contracts with account:", deployer.address);
  
  const balance = await hre.ethers.provider.getBalance(deployer.address);
  console.log("Account balance:", hre.ethers.formatEther(balance), "ETH\n");

  // Get constructor parameters from environment
  const adminAddress = process.env.ADMIN_ADDRESS || deployer.address;
  const complianceRegistryAddress = process.env.COMPLIANCE_REGISTRY_ADDRESS;
  
  console.log("Configuration:");
  console.log("- Admin Address:", adminAddress);
  console.log("- Compliance Registry:", complianceRegistryAddress || "⚠️  NOT SET (will use deployer)");
  console.log("");

  const deploymentData = {
    network: "unykorn-l1",
    chainId: 1337,
    deployer: deployer.address,
    timestamp: new Date().toISOString(),
    contracts: {}
  };

  // ========== 1. Deploy PolicyEngine ==========
  console.log("📋 Deploying PolicyEngine...");
  const PolicyEngine = await hre.ethers.getContractFactory("PolicyEngine");
  const policyEngine = await PolicyEngine.deploy(adminAddress);
  await policyEngine.waitForDeployment();
  const policyEngineAddress = await policyEngine.getAddress();
  
  console.log("✅ PolicyEngine deployed to:", policyEngineAddress);
  deploymentData.contracts.PolicyEngine = {
    address: policyEngineAddress,
    constructorArgs: [adminAddress]
  };
  console.log("");

  // ========== 2. Deploy LiquidityRouter ==========
  console.log("🔀 Deploying LiquidityRouter...");
  const LiquidityRouter = await hre.ethers.getContractFactory("LiquidityRouter");
  const liquidityRouter = await LiquidityRouter.deploy(adminAddress);
  await liquidityRouter.waitForDeployment();
  const liquidityRouterAddress = await liquidityRouter.getAddress();
  
  console.log("✅ LiquidityRouter deployed to:", liquidityRouterAddress);
  deploymentData.contracts.LiquidityRouter = {
    address: liquidityRouterAddress,
    constructorArgs: [adminAddress]
  };
  console.log("");

  // ========== 3. Deploy Worldline ==========
  console.log("🌍 Deploying Worldline (Main Orchestrator)...");
  const Worldline = await hre.ethers.getContractFactory("Worldline");
  const worldline = await Worldline.deploy(
    adminAddress,
    policyEngineAddress,
    liquidityRouterAddress
  );
  await worldline.waitForDeployment();
  const worldlineAddress = await worldline.getAddress();
  
  console.log("✅ Worldline deployed to:", worldlineAddress);
  deploymentData.contracts.Worldline = {
    address: worldlineAddress,
    constructorArgs: [adminAddress, policyEngineAddress, liquidityRouterAddress]
  };
  console.log("");

  // ========== Save Deployment Data ==========
  const deploymentDir = path.join(__dirname, "..", "deployments");
  if (!fs.existsSync(deploymentDir)) {
    fs.mkdirSync(deploymentDir, { recursive: true });
  }

  const filename = `worldline_deployment_${Date.now()}.json`;
  const filepath = path.join(deploymentDir, filename);
  fs.writeFileSync(filepath, JSON.stringify(deploymentData, null, 2));
  
  console.log("💾 Deployment data saved to:", filepath);
  console.log("");

  // ========== Deployment Summary ==========
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("🎉 WORLDLINE™ Settlement Infrastructure Deployment Complete!");
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("");
  console.log("📍 Contract Addresses:");
  console.log("   PolicyEngine:     ", policyEngineAddress);
  console.log("   LiquidityRouter:  ", liquidityRouterAddress);
  console.log("   Worldline:        ", worldlineAddress);
  console.log("");
  console.log("🔍 Verify contracts on Unykorn Explorer:");
  console.log(`   https://scan.unykorn.org/address/${policyEngineAddress}`);
  console.log(`   https://scan.unykorn.org/address/${liquidityRouterAddress}`);
  console.log(`   https://scan.unykorn.org/address/${worldlineAddress}`);
  console.log("");
  
  // ========== Verification Commands ==========
  console.log("📝 Verification Commands:");
  console.log("");
  console.log("npx hardhat verify --network unykorn \\");
  console.log(`  ${policyEngineAddress} \\`);
  console.log(`  "${adminAddress}"`);
  console.log("");
  console.log("npx hardhat verify --network unykorn \\");
  console.log(`  ${liquidityRouterAddress} \\`);
  console.log(`  "${adminAddress}"`);
  console.log("");
  console.log("npx hardhat verify --network unykorn \\");
  console.log(`  ${worldlineAddress} \\`);
  console.log(`  "${adminAddress}" \\`);
  console.log(`  "${policyEngineAddress}" \\`);
  console.log(`  "${liquidityRouterAddress}"`);
  console.log("");

  // ========== Next Steps ==========
  console.log("🚀 Next Steps:");
  console.log("");
  console.log("1. Configure Policy Rules:");
  console.log("   - Create KYC level policies");
  console.log("   - Set jurisdiction restrictions (whitelist/blacklist)");
  console.log("   - Configure settlement limits");
  console.log("   - Set time windows for trading");
  console.log("");
  console.log("2. Configure Liquidity Pools:");
  console.log("   - Create pools for each rail (Blockchain, SWIFT, Fedwire, Custodian)");
  console.log("   - Set liquidity availability and costs");
  console.log("   - Configure routing parameters (cost/speed/liquidity weights)");
  console.log("");
  console.log("3. Grant Roles:");
  console.log("   - POLICY_ADMIN_ROLE: Policy management");
  console.log("   - POLICY_OPERATOR_ROLE: Policy assignment to institutions");
  console.log("   - LIQUIDITY_PROVIDER_ROLE: Update pool liquidity");
  console.log("   - SETTLEMENT_OPERATOR_ROLE: Execute settlements");
  console.log("");
  console.log("4. Integrate with Compliance:");
  console.log("   - Deploy ComplianceRegistry (if not already deployed)");
  console.log("   - Link PolicyEngine to ComplianceRegistry");
  console.log("   - Configure KYC/AML checks");
  console.log("");
  console.log("5. Test Settlement Flow:");
  console.log("   - Create test settlement instruction");
  console.log("   - Verify policy evaluation works");
  console.log("   - Test route calculation");
  console.log("   - Execute test settlement");
  console.log("");
  console.log("═══════════════════════════════════════════════════════════════");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error("❌ Deployment failed:", error);
    process.exit(1);
  });
