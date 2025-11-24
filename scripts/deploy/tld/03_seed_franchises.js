/**
 * 03_seed_franchises.js
 * 
 * Seeds marquee franchises from config/franchises.json into FranchiseSlotNFT.
 * Links each franchise to its TLD, sets pricing/yield, and stores xContract addresses.
 * 
 * Usage:
 *   npx hardhat run scripts/deploy/tld/03_seed_franchises.js --network unykorn
 */

const fs = require('fs');
const path = require('path');

async function main() {
  console.log("\n=== 🏢 Seeding Marquee Franchises ===\n");

  const [deployer] = await ethers.getSigners();
  console.log(`Deployer: ${deployer.address}\n`);

  // Load deployment artifacts
  const deploymentPath = path.join(__dirname, '../../../deployments/tld/TLD_DEPLOYMENT_SUMMARY.json');
  if (!fs.existsSync(deploymentPath)) {
    throw new Error("TLD contracts not deployed. Run 01_deploy_tld_system.js first.");
  }

  const deployment = JSON.parse(fs.readFileSync(deploymentPath, 'utf8'));
  console.log("📄 Loaded TLD deployment artifacts\n");

  // Load franchise configurations
  const franchisesPath = path.join(__dirname, '../../../config/franchises.json');
  if (!fs.existsSync(franchisesPath)) {
    throw new Error("config/franchises.json not found");
  }

  const franchises = JSON.parse(fs.readFileSync(franchisesPath, 'utf8'));
  console.log(`📋 Loaded ${franchises.length} franchises from config\n`);

  // Connect to contracts
  const TLDRegistry = await ethers.getContractAt("TLDRegistry", deployment.addresses.TLDRegistry);
  const FranchiseSlotNFT = await ethers.getContractAt("FranchiseSlotNFT", deployment.addresses.FranchiseSlotNFT);

  const results = {
    timestamp: new Date().toISOString(),
    deployer: deployer.address,
    network: (await ethers.provider.getNetwork()).name,
    chainId: (await ethers.provider.getNetwork()).chainId,
    totalFranchises: franchises.length,
    franchises: [],
    stats: {
      success: 0,
      skipped: 0,
      failed: 0
    }
  };

  console.log("🔨 Minting franchises...\n");

  for (let i = 0; i < franchises.length; i++) {
    const franchise = franchises[i];
    const franchiseResult = {
      index: i + 1,
      name: franchise.name,
      tld: franchise.tld,
      region: franchise.region,
      status: 'pending'
    };

    try {
      // Find TLD by label
      const tldInfo = await TLDRegistry.getTldByLabel(franchise.tld);
      const tldId = tldInfo.tldId;

      if (!tldInfo.active) {
        franchiseResult.status = 'skipped';
        franchiseResult.reason = 'TLD not active';
        results.stats.skipped++;
        console.log(`⚠️  ${i + 1}/${franchises.length} - ${franchise.name} - TLD ${franchise.tld} not active`);
        results.franchises.push(franchiseResult);
        continue;
      }

      // Check if TLD can issue more franchises
      const franchiseStats = await TLDRegistry.getFranchiseStats(tldId);
      if (!franchiseStats.canIssue) {
        franchiseResult.status = 'skipped';
        franchiseResult.reason = 'TLD franchise limit reached';
        results.stats.skipped++;
        console.log(`⚠️  ${i + 1}/${franchises.length} - ${franchise.name} - Max franchises reached for ${franchise.tld}`);
        results.franchises.push(franchiseResult);
        continue;
      }

      // Prepare franchise metadata
      const franchisePrice = ethers.utils.parseEther(franchise.franchisePrice.toString());
      const projectedYield = ethers.utils.parseEther(franchise.projectedYield.toString());
      
      // For now, use deployer as operator. In production, assign to real operators.
      const operatorAddress = franchise.operator || deployer.address;

      // Mint franchise NFT
      const tx = await FranchiseSlotNFT.mintFranchise(
        tldId,
        franchise.region,
        franchise.industry || "General",
        operatorAddress,
        franchisePrice,
        projectedYield,
        ethers.constants.AddressZero // xContract will be set later
      );

      const receipt = await tx.wait();
      
      // Extract token ID from Transfer event
      const transferEvent = receipt.events.find(e => e.event === 'Transfer');
      const tokenId = transferEvent.args.tokenId.toString();

      franchiseResult.status = 'success';
      franchiseResult.tokenId = tokenId;
      franchiseResult.tldId = tldId.toString();
      franchiseResult.transactionHash = receipt.transactionHash;
      franchiseResult.franchisePrice = franchise.franchisePrice;
      franchiseResult.projectedYield = franchise.projectedYield;
      results.stats.success++;

      console.log(`✅ ${i + 1}/${franchises.length} - ${franchise.name} - Token #${tokenId}`);

      // Record franchise in TLDRegistry
      await TLDRegistry.recordFranchiseIssued(tldId, tokenId, operatorAddress);

    } catch (error) {
      franchiseResult.status = 'failed';
      franchiseResult.error = error.message;
      results.stats.failed++;
      console.log(`❌ ${i + 1}/${franchises.length} - ${franchise.name} - Error: ${error.message}`);
    }

    results.franchises.push(franchiseResult);

    // Rate limiting: 100ms between transactions
    if (i < franchises.length - 1) {
      await new Promise(resolve => setTimeout(resolve, 100));
    }
  }

  console.log("\n=== 📊 Franchise Seeding Summary ===\n");
  console.log(`✅ Success: ${results.stats.success}`);
  console.log(`⚠️  Skipped: ${results.stats.skipped}`);
  console.log(`❌ Failed:  ${results.stats.failed}`);
  console.log(`📦 Total:   ${franchises.length}\n`);

  // Save results
  const resultsDir = path.join(__dirname, '../../../deployments/tld');
  if (!fs.existsSync(resultsDir)) {
    fs.mkdirSync(resultsDir, { recursive: true });
  }

  const resultsPath = path.join(resultsDir, 'FRANCHISE_SEED_RESULTS.json');
  fs.writeFileSync(resultsPath, JSON.stringify(results, null, 2));
  console.log(`💾 Results saved to: ${resultsPath}\n`);

  // Print sample franchise details
  const successfulFranchises = results.franchises.filter(f => f.status === 'success').slice(0, 5);
  if (successfulFranchises.length > 0) {
    console.log("=== 🎯 Sample Franchises (first 5) ===\n");
    successfulFranchises.forEach(f => {
      console.log(`📍 ${f.name}`);
      console.log(`   TLD: ${f.tld} (ID: ${f.tldId})`);
      console.log(`   Token ID: ${f.tokenId}`);
      console.log(`   Region: ${f.region}`);
      console.log(`   Price: $${f.franchisePrice.toLocaleString()}`);
      console.log(`   Projected Yield: $${f.projectedYield.toLocaleString()}`);
      console.log(`   Explorer: https://scan.unykorn.org/token/${deployment.addresses.FranchiseSlotNFT}/instance/${f.tokenId}`);
      console.log();
    });
  }

  console.log("=== ✅ Franchise Seeding Complete ===\n");
  console.log("Next steps:");
  console.log("1. Verify franchises on explorer:");
  console.log(`   https://scan.unykorn.org/address/${deployment.addresses.FranchiseSlotNFT}`);
  console.log("2. Configure xContracts for revenue routing");
  console.log("3. Build TLD/Franchise dashboard UI");
  console.log("4. Enable franchise acquisition flows\n");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
