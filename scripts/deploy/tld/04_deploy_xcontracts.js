/**
 * 04_deploy_xcontracts.js
 * 
 * Deploys xContract templates for revenue routing:
 * - RevenueRouter (core routing logic)
 * - FranchiseAgreement (franchise-specific wrapper)
 * 
 * Usage:
 *   npx hardhat run scripts/deploy/tld/04_deploy_xcontracts.js --network unykorn
 */

const fs = require('fs');
const path = require('path');

async function main() {
  console.log("\n=== 💰 Deploying xContract Templates ===\n");

  const [deployer] = await ethers.getSigners();
  console.log(`Deployer: ${deployer.address}`);
  console.log(`Balance: ${ethers.utils.formatEther(await deployer.getBalance())} ETH\n`);

  // Load TLD deployment artifacts
  const tldDeploymentPath = path.join(__dirname, '../../../deployments/tld/TLD_DEPLOYMENT_SUMMARY.json');
  if (!fs.existsSync(tldDeploymentPath)) {
    throw new Error("TLD contracts not deployed. Run 01_deploy_tld_system.js first.");
  }

  const tldDeployment = JSON.parse(fs.readFileSync(tldDeploymentPath, 'utf8'));
  console.log("📄 Loaded TLD deployment artifacts\n");

  // Get core addresses (these should be from your RWA stack deployment)
  // For now, using placeholder - you'll replace with actual UnyUSD and treasury addresses
  const UNYUSD_ADDRESS = "0x0000000000000000000000000000000000000000"; // TODO: Replace with actual UnyUSD
  const PROTOCOL_TREASURY = deployer.address; // TODO: Replace with actual protocol treasury
  const VALIDATOR_REWARDS_POOL = deployer.address; // TODO: Replace with actual validator pool

  console.log("🔨 Deploying RevenueRouter...\n");

  const RevenueRouter = await ethers.getContractFactory("RevenueRouter");
  const revenueRouter = await RevenueRouter.deploy(
    UNYUSD_ADDRESS,
    PROTOCOL_TREASURY,
    VALIDATOR_REWARDS_POOL
  );
  await revenueRouter.deployed();

  console.log(`✅ RevenueRouter deployed to: ${revenueRouter.address}`);
  console.log(`   Default splits: 10% / 5% / 5% / 80%`);
  console.log(`   Payment token: ${UNYUSD_ADDRESS}`);
  console.log(`   Protocol treasury: ${PROTOCOL_TREASURY}`);
  console.log(`   Validator pool: ${VALIDATOR_REWARDS_POOL}\n`);

  // Create deployment summary
  const deployment = {
    timestamp: new Date().toISOString(),
    network: (await ethers.provider.getNetwork()).name,
    chainId: (await ethers.provider.getNetwork()).chainId,
    deployer: deployer.address,
    addresses: {
      RevenueRouter: revenueRouter.address,
      UnyUSD: UNYUSD_ADDRESS,
      ProtocolTreasury: PROTOCOL_TREASURY,
      ValidatorRewardsPool: VALIDATOR_REWARDS_POOL
    },
    configuration: {
      defaultSplits: {
        protocol: "10%",
        tldMaster: "5%",
        validator: "5%",
        operator: "80%"
      }
    }
  };

  // Save deployment artifacts
  const deploymentsDir = path.join(__dirname, '../../../deployments/tld');
  if (!fs.existsSync(deploymentsDir)) {
    fs.mkdirSync(deploymentsDir, { recursive: true });
  }

  const summaryPath = path.join(deploymentsDir, 'XCONTRACT_DEPLOYMENT_SUMMARY.json');
  fs.writeFileSync(summaryPath, JSON.stringify(deployment, null, 2));
  console.log(`💾 Deployment summary saved to: ${summaryPath}\n`);

  console.log("=== ✅ xContract Deployment Complete ===\n");
  console.log("Contract Addresses:");
  console.log(`RevenueRouter: ${revenueRouter.address}`);
  console.log();
  console.log("Explorer Links:");
  console.log(`https://scan.unykorn.org/address/${revenueRouter.address}`);
  console.log();
  console.log("Next Steps:");
  console.log("1. Update UNYUSD_ADDRESS, PROTOCOL_TREASURY, VALIDATOR_REWARDS_POOL with actual addresses");
  console.log("2. Configure routes for each franchise using RevenueRouter.configureRoute()");
  console.log("3. Update FranchiseSlotNFT to store xContract addresses");
  console.log("4. Deploy FranchiseAgreement instances for each franchise");
  console.log("5. Test revenue routing with small payments\n");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
