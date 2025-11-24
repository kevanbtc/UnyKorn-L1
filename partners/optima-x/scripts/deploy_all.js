const hre = require("hardhat");
const fs = require("fs");
const path = require("path");

/**
 * Deploy All OptimaGlobal.ai Contracts
 * 
 * Complete deployment of:
 * 1. Core Tokens (OUSD, OUSD+, OT-BILL)
 * 2. Compliance Infrastructure (ComplianceRegistry, KYCRegistry, SanctionsOracle)
 * 3. WORLDLINE Settlement (PolicyEngine, LiquidityRouter, Worldline)
 * 
 * OptimaGlobal.ai - Powered by Optima Global Financial and Optima International
 * Built on Unykorn L1 Infrastructure (ChainID 1337)
 */

async function main() {
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("🚀 OptimaGlobal.ai Complete Deployment");
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("");

  const [deployer] = await hre.ethers.getSigners();
  console.log("Deploying contracts with account:", deployer.address);
  
  const balance = await hre.ethers.provider.getBalance(deployer.address);
  console.log("Account balance:", hre.ethers.formatEther(balance), "ETH");
  console.log("");

  // Get constructor parameters from environment
  const adminAddress = process.env.ADMIN_ADDRESS || deployer.address;
  const treasuryAddress = process.env.TREASURY_ADDRESS || deployer.address;
  const custodianAddress = process.env.CUSTODIAN_ADDRESS || deployer.address;
  const reserveOracleAddress = process.env.RESERVE_ORACLE_ADDRESS || deployer.address;
  
  console.log("Configuration:");
  console.log("- Admin Address:", adminAddress);
  console.log("- Treasury Address:", treasuryAddress);
  console.log("- Custodian Address:", custodianAddress);
  console.log("- Reserve Oracle:", reserveOracleAddress);
  console.log("");

  const deploymentData = {
    network: "unykorn-l1",
    chainId: 1337,
    deployer: deployer.address,
    timestamp: new Date().toISOString(),
    contracts: {}
  };

  // ========== PHASE 1: COMPLIANCE INFRASTRUCTURE ==========
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("PHASE 1: Compliance Infrastructure");
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("");

  console.log("📋 Deploying ComplianceRegistry...");
  const ComplianceRegistry = await hre.ethers.getContractFactory("ComplianceRegistry");
  const complianceRegistry = await ComplianceRegistry.deploy(adminAddress);
  await complianceRegistry.waitForDeployment();
  const complianceRegistryAddress = await complianceRegistry.getAddress();
  console.log("✅ ComplianceRegistry:", complianceRegistryAddress);
  deploymentData.contracts.ComplianceRegistry = { address: complianceRegistryAddress, constructorArgs: [adminAddress] };

  console.log("🔍 Deploying KYCRegistry...");
  const KYCRegistry = await hre.ethers.getContractFactory("KYCRegistry");
  const kycRegistry = await KYCRegistry.deploy(adminAddress);
  await kycRegistry.waitForDeployment();
  const kycRegistryAddress = await kycRegistry.getAddress();
  console.log("✅ KYCRegistry:", kycRegistryAddress);
  deploymentData.contracts.KYCRegistry = { address: kycRegistryAddress, constructorArgs: [adminAddress] };

  console.log("⚠️  Deploying SanctionsOracle...");
  const SanctionsOracle = await hre.ethers.getContractFactory("SanctionsOracle");
  const sanctionsOracle = await SanctionsOracle.deploy(adminAddress);
  await sanctionsOracle.waitForDeployment();
  const sanctionsOracleAddress = await sanctionsOracle.getAddress();
  console.log("✅ SanctionsOracle:", sanctionsOracleAddress);
  deploymentData.contracts.SanctionsOracle = { address: sanctionsOracleAddress, constructorArgs: [adminAddress] };
  console.log("");

  // ========== PHASE 2: CORE TOKENS ==========
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("PHASE 2: Core Tokens");
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("");

  console.log("💵 Deploying OUSD (Stablecoin)...");
  const OUSD = await hre.ethers.getContractFactory("OUSD");
  const ousd = await OUSD.deploy(adminAddress, complianceRegistryAddress, reserveOracleAddress);
  await ousd.waitForDeployment();
  const ousdAddress = await ousd.getAddress();
  console.log("✅ OUSD:", ousdAddress);
  deploymentData.contracts.OUSD = { address: ousdAddress, constructorArgs: [adminAddress, complianceRegistryAddress, reserveOracleAddress] };

  console.log("📈 Deploying OUSD+ (Yield Note)...");
  const OUSDPlus = await hre.ethers.getContractFactory("OUSDPlus");
  const ousdPlus = await OUSDPlus.deploy(adminAddress, complianceRegistryAddress, treasuryAddress);
  await ousdPlus.waitForDeployment();
  const ousdPlusAddress = await ousdPlus.getAddress();
  console.log("✅ OUSD+:", ousdPlusAddress);
  deploymentData.contracts.OUSDPlus = { address: ousdPlusAddress, constructorArgs: [adminAddress, complianceRegistryAddress, treasuryAddress] };

  console.log("🏦 Deploying OT-BILL (T-Bill Fund)...");
  const OTBill = await hre.ethers.getContractFactory("OTBill");
  const otBill = await OTBill.deploy(adminAddress, complianceRegistryAddress, custodianAddress, treasuryAddress);
  await otBill.waitForDeployment();
  const otBillAddress = await otBill.getAddress();
  console.log("✅ OT-BILL:", otBillAddress);
  deploymentData.contracts.OTBill = { address: otBillAddress, constructorArgs: [adminAddress, complianceRegistryAddress, custodianAddress, treasuryAddress] };
  console.log("");

  // ========== PHASE 3: WORLDLINE SETTLEMENT ==========
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("PHASE 3: WORLDLINE™ Settlement Infrastructure");
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("");

  console.log("📋 Deploying PolicyEngine...");
  const PolicyEngine = await hre.ethers.getContractFactory("PolicyEngine");
  const policyEngine = await PolicyEngine.deploy(adminAddress);
  await policyEngine.waitForDeployment();
  const policyEngineAddress = await policyEngine.getAddress();
  console.log("✅ PolicyEngine:", policyEngineAddress);
  deploymentData.contracts.PolicyEngine = { address: policyEngineAddress, constructorArgs: [adminAddress] };

  console.log("🔀 Deploying LiquidityRouter...");
  const LiquidityRouter = await hre.ethers.getContractFactory("LiquidityRouter");
  const liquidityRouter = await LiquidityRouter.deploy(adminAddress);
  await liquidityRouter.waitForDeployment();
  const liquidityRouterAddress = await liquidityRouter.getAddress();
  console.log("✅ LiquidityRouter:", liquidityRouterAddress);
  deploymentData.contracts.LiquidityRouter = { address: liquidityRouterAddress, constructorArgs: [adminAddress] };

  console.log("🌍 Deploying Worldline (Main Orchestrator)...");
  const Worldline = await hre.ethers.getContractFactory("Worldline");
  const worldline = await Worldline.deploy(adminAddress, policyEngineAddress, liquidityRouterAddress);
  await worldline.waitForDeployment();
  const worldlineAddress = await worldline.getAddress();
  console.log("✅ Worldline:", worldlineAddress);
  deploymentData.contracts.Worldline = { address: worldlineAddress, constructorArgs: [adminAddress, policyEngineAddress, liquidityRouterAddress] };
  console.log("");

  // ========== Save Deployment Data ==========
  const deploymentDir = path.join(__dirname, "..", "deployments");
  if (!fs.existsSync(deploymentDir)) {
    fs.mkdirSync(deploymentDir, { recursive: true });
  }

  const filename = `full_deployment_${Date.now()}.json`;
  const filepath = path.join(deploymentDir, filename);
  fs.writeFileSync(filepath, JSON.stringify(deploymentData, null, 2));
  
  // Also save as "latest" for easy reference
  const latestFilepath = path.join(deploymentDir, "latest.json");
  fs.writeFileSync(latestFilepath, JSON.stringify(deploymentData, null, 2));

  console.log("💾 Deployment data saved to:", filepath);
  console.log("💾 Latest deployment saved to:", latestFilepath);
  console.log("");

  // ========== Deployment Summary ==========
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("🎉 OptimaGlobal.ai Complete Deployment Successful!");
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("");
  console.log("📍 Contract Addresses:");
  console.log("");
  console.log("COMPLIANCE INFRASTRUCTURE:");
  console.log("  ComplianceRegistry: ", complianceRegistryAddress);
  console.log("  KYCRegistry:        ", kycRegistryAddress);
  console.log("  SanctionsOracle:    ", sanctionsOracleAddress);
  console.log("");
  console.log("CORE TOKENS:");
  console.log("  OUSD:               ", ousdAddress);
  console.log("  OUSD+:              ", ousdPlusAddress);
  console.log("  OT-BILL:            ", otBillAddress);
  console.log("");
  console.log("WORLDLINE SETTLEMENT:");
  console.log("  PolicyEngine:       ", policyEngineAddress);
  console.log("  LiquidityRouter:    ", liquidityRouterAddress);
  console.log("  Worldline:          ", worldlineAddress);
  console.log("");
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("");
  console.log("🚀 Post-Deployment Configuration:");
  console.log("");
  console.log("1. Update .env file with deployed addresses");
  console.log("2. Register KYC providers (Chainalysis, Sumsub, Onfido)");
  console.log("3. Import sanctions lists (OFAC, UN, EU)");
  console.log("4. Configure policy rules and liquidity pools");
  console.log("5. Whitelist initial institutions");
  console.log("6. Set initial reserves for OUSD");
  console.log("7. Configure yield rate for OUSD+");
  console.log("8. Set initial NAV for OT-BILL");
  console.log("9. Grant necessary roles to operators");
  console.log("10. Run integration tests");
  console.log("");
  console.log("📚 Documentation: partners/optima-x/README.md");
  console.log("🌐 Website: https://optimaglobal.ai");
  console.log("");
  console.log("═══════════════════════════════════════════════════════════════");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error("❌ Deployment failed:", error);
    process.exit(1);
  });
