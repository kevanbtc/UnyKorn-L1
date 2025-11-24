const hre = require("hardhat");
const fs = require("fs");
const path = require("path");

/**
 * Seed TLDs from config/tlds.json
 * 
 * This script:
 * 1. Reads TLD configuration (150+ TLDs)
 * 2. Creates each TLD in TLDRegistry
 * 3. Mints corresponding soulbound TLDMasterNFT
 * 4. Sets default xContract revenue splits
 */

async function main() {
  const [deployer] = await hre.ethers.getSigners();
  
  console.log("=".repeat(80));
  console.log("🌐 UNYKORN TLD SEEDING");
  console.log("=".repeat(80));
  console.log(`\nSeeding from: ${deployer.address}\n`);

  // Load TLD deployments
  const deploymentsPath = path.join(__dirname, "../../../deployments/tld");
  const tldRegistryData = JSON.parse(
    fs.readFileSync(path.join(deploymentsPath, "TLDRegistry.json"), "utf8")
  );
  const tldMasterNFTData = JSON.parse(
    fs.readFileSync(path.join(deploymentsPath, "TLDMasterNFT.json"), "utf8")
  );

  const tldRegistryAddress = tldRegistryData.address;
  const tldMasterNFTAddress = tldMasterNFTData.address;

  console.log(`📋 TLDRegistry: ${tldRegistryAddress}`);
  console.log(`📋 TLDMasterNFT: ${tldMasterNFTAddress}\n`);

  // Get contract instances
  const tldRegistry = await hre.ethers.getContractAt("TLDRegistry", tldRegistryAddress);
  const tldMasterNFT = await hre.ethers.getContractAt("TLDMasterNFT", tldMasterNFTAddress);

  // Load TLD configuration
  const tldsConfigPath = path.join(__dirname, "../../../config/tlds.json");
  const tldsConfig = JSON.parse(fs.readFileSync(tldsConfigPath, "utf8"));

  console.log(`📊 Loading ${tldsConfig.length} TLDs from config...\n`);

  // Create protocol treasury vault (placeholder for now)
  // In production, this would be an ERC-6551 vault
  const protocolTreasury = deployer.address; // TODO: Replace with actual vault

  let successCount = 0;
  let skipCount = 0;
  const createdTlds = [];

  for (const tldConfig of tldsConfig) {
    const { label, category, status, premium, maxFranchises, description } = tldConfig;

    try {
      // Check if TLD already exists
      try {
        const existing = await tldRegistry.getTldByLabel(label);
        if (existing.label === label) {
          console.log(`⏭️  Skipping .${label} (already exists)`);
          skipCount++;
          continue;
        }
      } catch (e) {
        // TLD doesn't exist, proceed
      }

      // Create TLD in registry
      console.log(`🔨 Creating .${label} (${category}) - max ${maxFranchises} franchises...`);
      
      const tx = await tldRegistry.createTLD(
        label,
        category,
        protocolTreasury,
        tldMasterNFTAddress,
        tldMasterNFTAddress, // Placeholder for franchiseNFT
        maxFranchises,
        premium
      );
      
      const receipt = await tx.wait();
      
      // Get TLD ID from event
      const tldCreatedEvent = receipt.logs.find(
        log => log.fragment && log.fragment.name === "TLDCreated"
      );
      
      if (!tldCreatedEvent) {
        throw new Error("TLDCreated event not found");
      }

      const tldId = tldCreatedEvent.args[0];
      
      console.log(`   ✅ .${label} created (ID: ${tldId})`);
      
      // Mint TLDMasterNFT
      console.log(`   🎨 Minting soulbound TLDMasterNFT for .${label}...`);
      
      const tokenURI = `https://unykorn.org/api/tld/${label}/metadata.json`;
      const mintTx = await tldMasterNFT.mintMaster(
        protocolTreasury,
        tldId,
        label,
        category,
        tokenURI
      );
      
      await mintTx.wait();
      console.log(`   ✅ TLDMasterNFT minted\n`);

      createdTlds.push({
        label,
        category,
        tldId: tldId.toString(),
        status,
        premium,
        maxFranchises,
        description,
        masterOwner: protocolTreasury,
        tokenURI,
      });

      successCount++;

      // Small delay to avoid overwhelming RPC
      await new Promise(resolve => setTimeout(resolve, 100));

    } catch (error) {
      console.error(`   ❌ Failed to create .${label}:`, error.message);
    }
  }

  // Save seeding results
  const seedResultPath = path.join(deploymentsPath, "TLD_SEED_RESULTS.json");
  fs.writeFileSync(seedResultPath, JSON.stringify({
    seededAt: new Date().toISOString(),
    network: hre.network.name,
    totalTlds: tldsConfig.length,
    successCount,
    skipCount,
    failCount: tldsConfig.length - successCount - skipCount,
    tlds: createdTlds,
  }, null, 2));

  console.log("\n" + "=".repeat(80));
  console.log("✅ TLD SEEDING COMPLETE");
  console.log("=".repeat(80));
  console.log(`\n📊 Summary:`);
  console.log(`   Total TLDs in config: ${tldsConfig.length}`);
  console.log(`   Successfully created:  ${successCount}`);
  console.log(`   Skipped (existing):    ${skipCount}`);
  console.log(`   Failed:                ${tldsConfig.length - successCount - skipCount}`);
  
  console.log("\n🏆 Top Premium TLDs:");
  const premiumTlds = createdTlds.filter(t => t.premium).slice(0, 10);
  premiumTlds.forEach(tld => {
    console.log(`   • .${tld.label.padEnd(20)} (${tld.category})`);
  });
  
  console.log("\n📝 Next Steps:");
  console.log("   1. Run franchise seeder: npx hardhat run scripts/deploy/tld/03_seed_franchises.js");
  console.log("   2. Update TLD master owners with ERC-6551 vaults");
  console.log("   3. Configure custom xContract splits for premium TLDs");
  console.log("   4. Deploy TLD explorer dashboard\n");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error("❌ Seeding failed:", error);
    process.exit(1);
  });
