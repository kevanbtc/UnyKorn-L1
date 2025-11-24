const hre = require("hardhat");
const fs = require("fs");

async function main() {
  console.log("\n========================================");
  console.log("   UNYKORN RWA STACK - PHASE 2: RWA");
  console.log("========================================\n");

  const [deployer] = await hre.ethers.getSigners();
  console.log("Deploying from:", deployer.address);

  // Load Phase 1 addresses
  const phase1 = JSON.parse(fs.readFileSync('deployed_addresses.json')).phase1;
  console.log("\nUsing Phase 1 contracts:");
  console.log("SystemConfig:", phase1.SystemConfig);
  console.log("ComplianceRegistry:", phase1.ComplianceRegistry);

  // Deploy VaultProofNFT
  console.log("\n🏦 Deploying VaultProofNFT...");
  const VaultProofNFT = await hre.ethers.getContractFactory("VaultProofNFT");
  const vaultProofNFT = await VaultProofNFT.deploy(
    "Unykorn Vault Proof",
    "UVLT",
    "https://metadata.unykorn.org/vault/"
  );
  await vaultProofNFT.waitForDeployment();
  const vaultProofNFTAddress = await vaultProofNFT.getAddress();
  console.log("✓ VaultProofNFT deployed:", vaultProofNFTAddress);

  // Deploy CollateralManager
  console.log("\n💰 Deploying CollateralManager...");
  const CollateralManager = await hre.ethers.getContractFactory("CollateralManager");
  const collateralManager = await CollateralManager.deploy(
    deployer.address,
    deployer.address
  );
  await collateralManager.waitForDeployment();
  const collateralManagerAddress = await collateralManager.getAddress();
  console.log("✓ CollateralManager deployed:", collateralManagerAddress);

  // Deploy UnyUSDStablecoin
  console.log("\n💵 Deploying UnyUSDStablecoin...");
  const UnyUSDStablecoin = await hre.ethers.getContractFactory("UnyUSDStablecoin");
  const unyUSD = await UnyUSDStablecoin.deploy(
    deployer.address,
    deployer.address
  );
  await unyUSD.waitForDeployment();
  const unyUSDAddress = await unyUSD.getAddress();
  console.log("✓ UnyUSDStablecoin deployed:", unyUSDAddress);

  // Note: FractionalRWA is deployed per-asset, not as a template
  console.log("\n⏭️  Skipping FractionalRWA (deployed per-asset on-demand)");
  const fractionalRWAAddress = "0x0000000000000000000000000000000000000000";

  console.log("\n========================================");
  console.log("   PHASE 2 DEPLOYMENT COMPLETE");
  console.log("========================================");
  console.log("\nVaultProofNFT:", vaultProofNFTAddress);
  console.log("CollateralManager:", collateralManagerAddress);
  console.log("UnyUSDStablecoin:", unyUSDAddress);
  console.log("FractionalRWA:", fractionalRWAAddress);
  console.log("\n🔍 Verify on explorer:");
  console.log(`   https://scan.unykorn.org/address/${vaultProofNFTAddress}`);
  console.log(`   https://scan.unykorn.org/address/${collateralManagerAddress}`);
  console.log(`   https://scan.unykorn.org/address/${unyUSDAddress}`);
  console.log(`   https://scan.unykorn.org/address/${fractionalRWAAddress}`);
  console.log("\n✅ Proceed to Phase 3: Bridge Stack");
  console.log("   Run: npm run deploy:phase3\n");

  // Save addresses
  const addresses = JSON.parse(fs.readFileSync('deployed_addresses.json'));
  addresses.phase2 = {
    VaultProofNFT: vaultProofNFTAddress,
    CollateralManager: collateralManagerAddress,
    UnyUSDStablecoin: unyUSDAddress,
    FractionalRWA: fractionalRWAAddress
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
