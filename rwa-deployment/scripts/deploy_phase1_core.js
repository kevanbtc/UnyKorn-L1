const hre = require("hardhat");

async function main() {
  console.log("\n========================================");
  console.log("   UNYKORN RWA STACK - PHASE 1: CORE");
  console.log("========================================\n");

  const [deployer] = await hre.ethers.getSigners();
  console.log("Deploying from:", deployer.address);
  console.log("Balance:", hre.ethers.formatEther(await hre.ethers.provider.getBalance(deployer.address)), "ETH\n");

  // Deploy SystemConfig
  console.log("📋 Deploying SystemConfig...");
  const SystemConfig = await hre.ethers.getContractFactory("SystemConfig");
  const systemConfig = await SystemConfig.deploy(deployer.address, "1.0.0");
  await systemConfig.waitForDeployment();
  const systemConfigAddress = await systemConfig.getAddress();
  console.log("✓ SystemConfig deployed:", systemConfigAddress);

  // Deploy ComplianceRegistry
  console.log("\n🔐 Deploying ComplianceRegistry...");
  const ComplianceRegistry = await hre.ethers.getContractFactory("ComplianceRegistry");
  const complianceRegistry = await ComplianceRegistry.deploy(deployer.address);
  await complianceRegistry.waitForDeployment();
  const complianceRegistryAddress = await complianceRegistry.getAddress();
  console.log("✓ ComplianceRegistry deployed:", complianceRegistryAddress);

  console.log("\n========================================");
  console.log("   PHASE 1 DEPLOYMENT COMPLETE");
  console.log("========================================");
  console.log("\nSystemConfig:", systemConfigAddress);
  console.log("ComplianceRegistry:", complianceRegistryAddress);
  console.log("\n🔍 Verify on explorer:");
  console.log(`   https://scan.unykorn.org/address/${systemConfigAddress}`);
  console.log(`   https://scan.unykorn.org/address/${complianceRegistryAddress}`);
  console.log("\n✅ Proceed to Phase 2: RWA Stack");
  console.log("   Run: npm run deploy:phase2\n");

  // Save addresses
  const fs = require('fs');
  const addresses = {
    phase1: {
      SystemConfig: systemConfigAddress,
      ComplianceRegistry: complianceRegistryAddress
    }
  };
  fs.writeFileSync('deployed_addresses.json', JSON.stringify(addresses, null, 2));
  console.log("📝 Addresses saved to deployed_addresses.json\n");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
