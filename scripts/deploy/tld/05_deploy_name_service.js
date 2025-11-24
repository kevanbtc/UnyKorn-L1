/**
 * 05_deploy_name_service.js
 * 
 * Deploys Unykorn Name Service (UNS) and seeds initial names
 * for franchises, TLDs, and validators.
 * 
 * Usage:
 *   npx hardhat run scripts/deploy/tld/05_deploy_name_service.js --network unykorn
 */

const fs = require('fs');
const path = require('path');

async function main() {
  console.log("\n=== 📛 Deploying Unykorn Name Service ===\n");

  const [deployer] = await ethers.getSigners();
  console.log(`Deployer: ${deployer.address}\n`);

  // Deploy UNS contract
  console.log("🔨 Deploying UnykornNameService...\n");
  
  const UNS = await ethers.getContractFactory("UnykornNameService");
  const uns = await UNS.deploy();
  await uns.deployed();

  console.log(`✅ UnykornNameService deployed to: ${uns.address}\n`);

  // Load franchise and TLD data
  const franchisesPath = path.join(__dirname, '../../../config/franchises.json');
  const tldsPath = path.join(__dirname, '../../../config/tlds.json');
  
  let franchises = [];
  let tlds = [];
  
  if (fs.existsSync(franchisesPath)) {
    franchises = JSON.parse(fs.readFileSync(franchisesPath, 'utf8'));
  }
  
  if (fs.existsSync(tldsPath)) {
    tlds = JSON.parse(fs.readFileSync(tldsPath, 'utf8'));
  }

  console.log(`📋 Loaded ${franchises.length} franchises and ${tlds.length} TLDs\n`);

  // Prepare batch registration data
  const names = [];
  const owners = [];
  const categories = [];

  // Add franchise names
  franchises.forEach(franchise => {
    const name = `${franchise.name.toLowerCase().replace(/\s+/g, '-')}.${franchise.tld}`;
    names.push(name);
    owners.push(franchise.operator || deployer.address);
    categories.push('franchise');
  });

  // Add TLD names
  tlds.slice(0, 20).forEach(tld => {
    const name = `master.${tld.label}`;
    names.push(name);
    owners.push(deployer.address); // Will be updated with actual TLD master owners
    categories.push('tld');
  });

  // Add validator names
  for (let i = 0; i < 4; i++) {
    names.push(`validator-${i}.unykorn`);
    owners.push(deployer.address); // Will be updated with actual validator addresses
    categories.push('validator');
  }

  console.log(`🔨 Registering ${names.length} names...\n`);

  // Batch register in chunks of 50 to avoid gas limits
  const CHUNK_SIZE = 50;
  let registered = 0;

  for (let i = 0; i < names.length; i += CHUNK_SIZE) {
    const chunkNames = names.slice(i, i + CHUNK_SIZE);
    const chunkOwners = owners.slice(i, i + CHUNK_SIZE);
    const chunkCategories = categories.slice(i, i + CHUNK_SIZE);

    try {
      const tx = await uns.batchRegister(chunkNames, chunkOwners, chunkCategories);
      await tx.wait();
      
      registered += chunkNames.length;
      console.log(`✅ Registered ${registered} / ${names.length} names`);
    } catch (error) {
      console.log(`⚠️  Error registering chunk ${i}-${i + CHUNK_SIZE}: ${error.message}`);
    }

    // Rate limiting
    await new Promise(resolve => setTimeout(resolve, 100));
  }

  console.log(`\n✅ Name registration complete\n`);

  // Save deployment artifacts
  const deployment = {
    timestamp: new Date().toISOString(),
    network: (await ethers.provider.getNetwork()).name,
    chainId: (await ethers.provider.getNetwork()).chainId,
    deployer: deployer.address,
    address: uns.address,
    namesRegistered: registered,
    sampleNames: names.slice(0, 10)
  };

  const deploymentsDir = path.join(__dirname, '../../../deployments/tld');
  if (!fs.existsSync(deploymentsDir)) {
    fs.mkdirSync(deploymentsDir, { recursive: true });
  }

  const summaryPath = path.join(deploymentsDir, 'UNS_DEPLOYMENT_SUMMARY.json');
  fs.writeFileSync(summaryPath, JSON.stringify(deployment, null, 2));
  console.log(`💾 Deployment summary saved to: ${summaryPath}\n`);

  console.log("=== ✅ Name Service Deployment Complete ===\n");
  console.log(`Contract Address: ${uns.address}`);
  console.log(`Explorer: https://scan.unykorn.org/address/${uns.address}`);
  console.log();
  console.log("Sample registered names:");
  names.slice(0, 5).forEach((name, idx) => {
    console.log(`  ${name} → ${owners[idx].slice(0, 10)}...`);
  });
  console.log();
  console.log("Next Steps:");
  console.log("1. Verify contract on explorer");
  console.log("2. Update Blockscout .env with:");
  console.log(`   NEXT_PUBLIC_UNS_CONTRACT=${uns.address}`);
  console.log("3. Configure name resolution API");
  console.log("4. Update franchise/TLD owners with actual addresses");
  console.log();
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
