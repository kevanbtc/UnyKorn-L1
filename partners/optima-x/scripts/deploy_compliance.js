const hre = require("hardhat");
const fs = require("fs");
const path = require("path");

/**
 * Deploy Compliance Infrastructure
 * 
 * Deploys:
 * 1. ComplianceRegistry - Master compliance coordination
 * 2. KYCRegistry - KYC verification and document management
 * 3. SanctionsOracle - Real-time sanctions screening
 * 
 * OptimaGlobal.ai - Powered by Optima Global Financial and Optima International
 * Built on Unykorn L1 Infrastructure (ChainID 1337)
 */

async function main() {
  console.log("🛡️  Deploying Compliance Infrastructure to Unykorn L1...\n");

  const [deployer] = await hre.ethers.getSigners();
  console.log("Deploying contracts with account:", deployer.address);
  
  const balance = await hre.ethers.provider.getBalance(deployer.address);
  console.log("Account balance:", hre.ethers.formatEther(balance), "ETH\n");

  // Get constructor parameters from environment
  const adminAddress = process.env.ADMIN_ADDRESS || deployer.address;
  
  console.log("Configuration:");
  console.log("- Admin Address:", adminAddress);
  console.log("");

  const deploymentData = {
    network: "unykorn-l1",
    chainId: 1337,
    deployer: deployer.address,
    timestamp: new Date().toISOString(),
    contracts: {}
  };

  // ========== 1. Deploy ComplianceRegistry ==========
  console.log("📋 Deploying ComplianceRegistry...");
  const ComplianceRegistry = await hre.ethers.getContractFactory("ComplianceRegistry");
  const complianceRegistry = await ComplianceRegistry.deploy(adminAddress);
  await complianceRegistry.waitForDeployment();
  const complianceRegistryAddress = await complianceRegistry.getAddress();
  
  console.log("✅ ComplianceRegistry deployed to:", complianceRegistryAddress);
  deploymentData.contracts.ComplianceRegistry = {
    address: complianceRegistryAddress,
    constructorArgs: [adminAddress]
  };
  console.log("");

  // ========== 2. Deploy KYCRegistry ==========
  console.log("🔍 Deploying KYCRegistry...");
  const KYCRegistry = await hre.ethers.getContractFactory("KYCRegistry");
  const kycRegistry = await KYCRegistry.deploy(adminAddress);
  await kycRegistry.waitForDeployment();
  const kycRegistryAddress = await kycRegistry.getAddress();
  
  console.log("✅ KYCRegistry deployed to:", kycRegistryAddress);
  deploymentData.contracts.KYCRegistry = {
    address: kycRegistryAddress,
    constructorArgs: [adminAddress]
  };
  console.log("");

  // ========== 3. Deploy SanctionsOracle ==========
  console.log("⚠️  Deploying SanctionsOracle...");
  const SanctionsOracle = await hre.ethers.getContractFactory("SanctionsOracle");
  const sanctionsOracle = await SanctionsOracle.deploy(adminAddress);
  await sanctionsOracle.waitForDeployment();
  const sanctionsOracleAddress = await sanctionsOracle.getAddress();
  
  console.log("✅ SanctionsOracle deployed to:", sanctionsOracleAddress);
  deploymentData.contracts.SanctionsOracle = {
    address: sanctionsOracleAddress,
    constructorArgs: [adminAddress]
  };
  console.log("");

  // ========== Save Deployment Data ==========
  const deploymentDir = path.join(__dirname, "..", "deployments");
  if (!fs.existsSync(deploymentDir)) {
    fs.mkdirSync(deploymentDir, { recursive: true });
  }

  const filename = `compliance_deployment_${Date.now()}.json`;
  const filepath = path.join(deploymentDir, filename);
  fs.writeFileSync(filepath, JSON.stringify(deploymentData, null, 2));
  
  console.log("💾 Deployment data saved to:", filepath);
  console.log("");

  // ========== Deployment Summary ==========
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("🎉 Compliance Infrastructure Deployment Complete!");
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("");
  console.log("📍 Contract Addresses:");
  console.log("   ComplianceRegistry: ", complianceRegistryAddress);
  console.log("   KYCRegistry:        ", kycRegistryAddress);
  console.log("   SanctionsOracle:    ", sanctionsOracleAddress);
  console.log("");
  console.log("🔍 Verify contracts on Unykorn Explorer:");
  console.log(`   https://scan.unykorn.org/address/${complianceRegistryAddress}`);
  console.log(`   https://scan.unykorn.org/address/${kycRegistryAddress}`);
  console.log(`   https://scan.unykorn.org/address/${sanctionsOracleAddress}`);
  console.log("");
  
  // ========== Verification Commands ==========
  console.log("📝 Verification Commands:");
  console.log("");
  console.log("npx hardhat verify --network unykorn \\");
  console.log(`  ${complianceRegistryAddress} \\`);
  console.log(`  "${adminAddress}"`);
  console.log("");
  console.log("npx hardhat verify --network unykorn \\");
  console.log(`  ${kycRegistryAddress} \\`);
  console.log(`  "${adminAddress}"`);
  console.log("");
  console.log("npx hardhat verify --network unykorn \\");
  console.log(`  ${sanctionsOracleAddress} \\`);
  console.log(`  "${adminAddress}"`);
  console.log("");

  // ========== Next Steps ==========
  console.log("🚀 Next Steps:");
  console.log("");
  console.log("1. Register KYC Providers:");
  console.log("   - Chainalysis: Transaction monitoring and KYC");
  console.log("   - Elliptic: Crypto risk intelligence");
  console.log("   - Sumsub: Identity verification");
  console.log("   - Onfido: Document verification");
  console.log("");
  console.log("2. Configure Compliance Parameters:");
  console.log("   - Set KYC expiration period (default: 365 days)");
  console.log("   - Configure accredited investor requirements ($1M net worth)");
  console.log("   - Set QIB requirements ($100M securities)");
  console.log("   - Configure screening validity period (default: 7 days)");
  console.log("");
  console.log("3. Import Sanctions Lists:");
  console.log("   - OFAC SDN list (US Treasury)");
  console.log("   - UN Consolidated List");
  console.log("   - EU Consolidated Financial Sanctions List");
  console.log("   - UK HM Treasury Consolidated List");
  console.log("");
  console.log("4. Verify Test Entities:");
  console.log("   - Verify institutional KYC for test accounts");
  console.log("   - Grant accredited investor status");
  console.log("   - Grant QIB status for qualified institutions");
  console.log("   - Screen against sanctions lists");
  console.log("");
  console.log("5. Integrate with Core Tokens:");
  console.log("   - Update OUSD to use ComplianceRegistry");
  console.log("   - Update OUSD+ to check accredited investor status");
  console.log("   - Update OT-BILL to check QIB status");
  console.log("   - Enable sanctions screening for all transfers");
  console.log("");
  console.log("6. Grant Roles:");
  console.log("   - COMPLIANCE_ADMIN_ROLE: Manage compliance policies");
  console.log("   - COMPLIANCE_OFFICER_ROLE: Update entity statuses");
  console.log("   - KYC_PROVIDER_ROLE: Verify KYC and documents");
  console.log("   - ORACLE_UPDATER_ROLE: Update sanctions lists");
  console.log("   - SCREENER_ROLE: Perform sanctions screening");
  console.log("");
  console.log("7. Register Data Feeds:");
  console.log("   - Register Chainalysis data feed");
  console.log("   - Register Elliptic data feed");
  console.log("   - Set up automated sanctions list updates");
  console.log("");
  console.log("8. Test Compliance Flow:");
  console.log("   - Verify test entity KYC");
  console.log("   - Screen entity against sanctions");
  console.log("   - Check compliance status");
  console.log("   - Test transaction blocking for sanctioned addresses");
  console.log("");
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("");
  console.log("⚠️  IMPORTANT: Add these addresses to your .env file:");
  console.log("");
  console.log(`COMPLIANCE_REGISTRY_ADDRESS=${complianceRegistryAddress}`);
  console.log(`KYC_REGISTRY_ADDRESS=${kycRegistryAddress}`);
  console.log(`SANCTIONS_ORACLE_ADDRESS=${sanctionsOracleAddress}`);
  console.log("");
  console.log("═══════════════════════════════════════════════════════════════");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error("❌ Deployment failed:", error);
    process.exit(1);
  });
