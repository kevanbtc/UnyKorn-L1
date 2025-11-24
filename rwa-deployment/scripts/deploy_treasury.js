const hre = require("hardhat");
const fs = require("fs");

async function main() {
  console.log("\n========================================");
  console.log("   UNYKORN TREASURY DEPLOYMENT");
  console.log("========================================\n");

  const [deployer] = await hre.ethers.getSigners();
  console.log("Deploying from:", deployer.address);
  console.log("Balance:", hre.ethers.formatEther(await hre.ethers.provider.getBalance(deployer.address)), "ETH\n");

  // Deploy Treasury
  console.log("🏦 Deploying UnykornTreasury...");
  const Treasury = await hre.ethers.getContractFactory("UnykornTreasury");
  const treasury = await Treasury.deploy(deployer.address);
  await treasury.waitForDeployment();
  const treasuryAddress = await treasury.getAddress();
  console.log("✓ UnykornTreasury deployed:", treasuryAddress);

  // Deploy Reporter
  console.log("\n📊 Deploying TreasuryReporter...");
  const Reporter = await hre.ethers.getContractFactory("TreasuryReporter");
  const reporter = await Reporter.deploy(treasuryAddress);
  await reporter.waitForDeployment();
  const reporterAddress = await reporter.getAddress();
  console.log("✓ TreasuryReporter deployed:", reporterAddress);

  // Create initial vault with 10,000 ETH
  console.log("\n💰 Creating Initial Treasury Vault...");
  const lockDuration = 365 * 24 * 60 * 60; // 1 year
  const initialDeposit = hre.ethers.parseEther("10000");
  
  const createVaultTx = await treasury.createVault(
    "Unykorn Sovereign Reserves - Genesis Vault",
    lockDuration,
    { value: initialDeposit }
  );
  await createVaultTx.wait();
  console.log("✓ Genesis vault created with 10,000 ETH locked for 1 year");

  // Generate first report
  console.log("\n📈 Generating First Treasury Report...");
  const reportTx = await reporter.generateReport();
  await reportTx.wait();
  const reportData = await reporter.getLatestReport();
  console.log("✓ Report generated:");
  console.log("  - Total Treasury:", hre.ethers.formatEther(reportData.totalTreasuryETH), "ETH");
  console.log("  - Locked:", hre.ethers.formatEther(reportData.lockedTreasuryETH), "ETH");
  console.log("  - Available:", hre.ethers.formatEther(reportData.availableTreasuryETH), "ETH");

  console.log("\n========================================");
  console.log("   TREASURY DEPLOYMENT COMPLETE");
  console.log("========================================");
  console.log("\nTreasury Contract:", treasuryAddress);
  console.log("Reporter Contract:", reporterAddress);
  console.log("\n🔍 Verify on explorer:");
  console.log(`   https://scan.unykorn.org/address/${treasuryAddress}`);
  console.log(`   https://scan.unykorn.org/address/${reporterAddress}`);
  console.log("\n✅ Treasury is now tracking chain value");
  console.log("✅ Explorer can query TreasuryReporter.getCurrentChainValue()");
  console.log("✅ 10,000 ETH locked as sovereign reserves\n");

  // Save addresses
  const addresses = JSON.parse(fs.readFileSync('deployed_addresses.json'));
  addresses.treasury = {
    UnykornTreasury: treasuryAddress,
    TreasuryReporter: reporterAddress,
    genesisVaultId: 0,
    initialReserves: "10000"
  };
  fs.writeFileSync('deployed_addresses.json', JSON.stringify(addresses, null, 2));
  console.log("📝 Treasury addresses saved to deployed_addresses.json\n");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
