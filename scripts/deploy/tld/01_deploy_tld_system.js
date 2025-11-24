const hre = require("hardhat");
const fs = require("fs");
const path = require("path");

/**
 * Deploy TLD System Contracts
 * 
 * This script deploys the complete TLD infrastructure:
 * 1. TLDRegistry - Central registry for all TLDs
 * 2. TLDMasterNFT - Soulbound NFTs for TLD ownership
 * 3. FranchiseSlotNFT - Franchise licenses under TLDs
 * 4. SubPassNFT - Subscription passes for franchises
 */

async function main() {
  const [deployer] = await hre.ethers.getSigners();
  
  console.log("=".repeat(80));
  console.log("🚀 UNYKORN TLD SYSTEM DEPLOYMENT");
  console.log("=".repeat(80));
  console.log(`\nDeploying from: ${deployer.address}`);
  console.log(`Balance: ${hre.ethers.formatEther(await deployer.provider.getBalance(deployer.address))} UNY\n`);

  // Load existing deployments
  const deploymentsPath = path.join(__dirname, "../../../deployments");
  const systemConfigPath = path.join(deploymentsPath, "SystemConfig.json");
  
  if (!fs.existsSync(systemConfigPath)) {
    throw new Error("SystemConfig not found. Deploy core contracts first.");
  }

  const systemConfigData = JSON.parse(fs.readFileSync(systemConfigPath, "utf8"));
  const systemConfigAddress = systemConfigData.address;
  const complianceRegistryData = JSON.parse(
    fs.readFileSync(path.join(deploymentsPath, "ComplianceRegistry.json"), "utf8")
  );
  const complianceRegistryAddress = complianceRegistryData.address;

  console.log(`📋 SystemConfig: ${systemConfigAddress}`);
  console.log(`📋 ComplianceRegistry: ${complianceRegistryAddress}\n`);

  // 1. Deploy TLDRegistry
  console.log("1️⃣  Deploying TLDRegistry...");
  const TLDRegistry = await hre.ethers.getContractFactory("TLDRegistry");
  const tldRegistry = await TLDRegistry.deploy(systemConfigAddress);
  await tldRegistry.waitForDeployment();
  const tldRegistryAddress = await tldRegistry.getAddress();
  console.log(`   ✅ TLDRegistry deployed: ${tldRegistryAddress}\n`);

  // 2. Deploy TLDMasterNFT
  console.log("2️⃣  Deploying TLDMasterNFT (Soulbound)...");
  const TLDMasterNFT = await hre.ethers.getContractFactory("TLDMasterNFT");
  const tldMasterNFT = await TLDMasterNFT.deploy(
    systemConfigAddress,
    tldRegistryAddress
  );
  await tldMasterNFT.waitForDeployment();
  const tldMasterNFTAddress = await tldMasterNFT.getAddress();
  console.log(`   ✅ TLDMasterNFT deployed: ${tldMasterNFTAddress}\n`);

  // 3. Deploy FranchiseSlotNFT
  console.log("3️⃣  Deploying FranchiseSlotNFT...");
  const FranchiseSlotNFT = await hre.ethers.getContractFactory("FranchiseSlotNFT");
  const franchiseSlotNFT = await FranchiseSlotNFT.deploy(
    systemConfigAddress,
    tldRegistryAddress,
    complianceRegistryAddress
  );
  await franchiseSlotNFT.waitForDeployment();
  const franchiseSlotNFTAddress = await franchiseSlotNFT.getAddress();
  console.log(`   ✅ FranchiseSlotNFT deployed: ${franchiseSlotNFTAddress}\n`);

  // 4. Deploy SubPassNFT
  console.log("4️⃣  Deploying SubPassNFT (ERC-1155)...");
  const SubPassNFT = await hre.ethers.getContractFactory("SubPassNFT");
  const subPassNFT = await SubPassNFT.deploy(
    systemConfigAddress,
    complianceRegistryAddress
  );
  await subPassNFT.waitForDeployment();
  const subPassNFTAddress = await subPassNFT.getAddress();
  console.log(`   ✅ SubPassNFT deployed: ${subPassNFTAddress}\n`);

  // Grant roles
  console.log("5️⃣  Granting roles...");
  
  // Grant TLDRegistry MINTER_ROLE on TLDMasterNFT
  const MINTER_ROLE = await tldMasterNFT.MINTER_ROLE();
  console.log("   • Granting MINTER_ROLE to TLDRegistry on TLDMasterNFT...");
  await tldMasterNFT.grantRole(MINTER_ROLE, tldRegistryAddress);
  
  // Grant deployer MINTER_ROLE on FranchiseSlotNFT
  console.log("   • Granting MINTER_ROLE to deployer on FranchiseSlotNFT...");
  await franchiseSlotNFT.grantRole(MINTER_ROLE, deployer.address);
  
  // Grant deployer MINTER_ROLE on SubPassNFT
  console.log("   • Granting MINTER_ROLE to deployer on SubPassNFT...");
  await subPassNFT.grantRole(MINTER_ROLE, deployer.address);
  
  console.log("   ✅ Roles granted\n");

  // Save deployments
  const tldDeployments = {
    TLDRegistry: {
      address: tldRegistryAddress,
      abi: TLDRegistry.interface.formatJson(),
      deployedAt: new Date().toISOString(),
      network: hre.network.name,
      deployer: deployer.address,
    },
    TLDMasterNFT: {
      address: tldMasterNFTAddress,
      abi: TLDMasterNFT.interface.formatJson(),
      deployedAt: new Date().toISOString(),
      network: hre.network.name,
      deployer: deployer.address,
      soulbound: true,
    },
    FranchiseSlotNFT: {
      address: franchiseSlotNFTAddress,
      abi: FranchiseSlotNFT.interface.formatJson(),
      deployedAt: new Date().toISOString(),
      network: hre.network.name,
      deployer: deployer.address,
    },
    SubPassNFT: {
      address: subPassNFTAddress,
      abi: SubPassNFT.interface.formatJson(),
      deployedAt: new Date().toISOString(),
      network: hre.network.name,
      deployer: deployer.address,
      standard: "ERC-1155",
    },
  };

  // Create TLD deployments directory
  const tldDeploymentsPath = path.join(deploymentsPath, "tld");
  if (!fs.existsSync(tldDeploymentsPath)) {
    fs.mkdirSync(tldDeploymentsPath, { recursive: true });
  }

  // Save individual files
  for (const [name, data] of Object.entries(tldDeployments)) {
    const filePath = path.join(tldDeploymentsPath, `${name}.json`);
    fs.writeFileSync(filePath, JSON.stringify(data, null, 2));
    console.log(`💾 Saved: ${name}.json`);
  }

  // Save combined deployment summary
  const summaryPath = path.join(tldDeploymentsPath, "TLD_DEPLOYMENT_SUMMARY.json");
  fs.writeFileSync(summaryPath, JSON.stringify({
    deployedAt: new Date().toISOString(),
    network: hre.network.name,
    deployer: deployer.address,
    contracts: {
      TLDRegistry: tldRegistryAddress,
      TLDMasterNFT: tldMasterNFTAddress,
      FranchiseSlotNFT: franchiseSlotNFTAddress,
      SubPassNFT: subPassNFTAddress,
    },
    dependencies: {
      SystemConfig: systemConfigAddress,
      ComplianceRegistry: complianceRegistryAddress,
    },
  }, null, 2));

  console.log("\n" + "=".repeat(80));
  console.log("✅ TLD SYSTEM DEPLOYMENT COMPLETE");
  console.log("=".repeat(80));
  console.log("\n📋 Contract Addresses:");
  console.log(`   TLDRegistry:       ${tldRegistryAddress}`);
  console.log(`   TLDMasterNFT:      ${tldMasterNFTAddress} (SOULBOUND)`);
  console.log(`   FranchiseSlotNFT:  ${franchiseSlotNFTAddress}`);
  console.log(`   SubPassNFT:        ${subPassNFTAddress} (ERC-1155)`);
  
  console.log("\n🔗 Explorer Links:");
  console.log(`   TLDRegistry:       https://scan.unykorn.org/address/${tldRegistryAddress}`);
  console.log(`   TLDMasterNFT:      https://scan.unykorn.org/address/${tldMasterNFTAddress}`);
  console.log(`   FranchiseSlotNFT:  https://scan.unykorn.org/address/${franchiseSlotNFTAddress}`);
  console.log(`   SubPassNFT:        https://scan.unykorn.org/address/${subPassNFTAddress}`);
  
  console.log("\n📝 Next Steps:");
  console.log("   1. Run seed script to create 150+ TLDs: npx hardhat run scripts/deploy/tld/02_seed_tlds.js");
  console.log("   2. Run franchise seeder: npx hardhat run scripts/deploy/tld/03_seed_franchises.js");
  console.log("   3. Update Blockscout to show TLD dashboard");
  console.log("   4. Configure xContracts for revenue splits\n");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error("❌ Deployment failed:", error);
    process.exit(1);
  });
