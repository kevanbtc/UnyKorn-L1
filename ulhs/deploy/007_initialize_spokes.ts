import { HardhatRuntimeEnvironment } from "hardhat/types";
import { DeployFunction } from "hardhat-deploy/types";
import { ethers } from "hardhat";

const func: DeployFunction = async function (hre: HardhatRuntimeEnvironment) {
  const { deployments, getNamedAccounts } = hre;
  const { get } = deployments;
  const { deployer } = await getNamedAccounts();

  console.log("\n🚀 Initializing Spokes and Credit Lines...");

  // Get deployed contracts
  const liquidityHub = await get("LiquidityHub");
  const celticSpoke = await get("CelticSpoke");
  const deFiSpoke = await get("DeFiSpoke");
  const assetRegistry = await get("AssetRegistry");

  const liquidityHubContract = await ethers.getContractAt("LiquidityHub", liquidityHub.address);
  const celticSpokeContract = await ethers.getContractAt("SpokeBase", celticSpoke.address);
  const deFiSpokeContract = await ethers.getContractAt("SpokeBase", deFiSpoke.address);

  console.log("\n💰 Allocating credit lines to Spokes...");

  // Allocate credit line to Celtic Spoke (PERMISSIONED)
  // Celtic gets $10M credit line for institutional lending
  const celticCreditLine = ethers.parseUnits("10000000", 6); // 10M USDC (6 decimals)
  const tx1 = await liquidityHubContract.allocateCreditToSpoke(
    celticSpoke.address,
    celticCreditLine
  );
  await tx1.wait();
  console.log(`✅ Allocated ${ethers.formatUnits(celticCreditLine, 6)} USDC credit to CelticSpoke`);

  // Allocate credit line to DeFi Spoke (PERMISSIONLESS)
  // DeFi gets $5M credit line for retail DeFi lending
  const deFiCreditLine = ethers.parseUnits("5000000", 6); // 5M USDC
  const tx2 = await liquidityHubContract.allocateCreditToSpoke(
    deFiSpoke.address,
    deFiCreditLine
  );
  await tx2.wait();
  console.log(`✅ Allocated ${ethers.formatUnits(deFiCreditLine, 6)} USDC credit to DeFiSpoke`);

  console.log("\n🔗 Registering Spokes with LiquidityHub...");

  // Register Celtic Spoke
  const tx3 = await liquidityHubContract.registerSpoke(
    celticSpoke.address,
    "Celtic Spoke",
    "Institutional lending for Celtic clients"
  );
  await tx3.wait();
  console.log("✅ Registered CelticSpoke");

  // Register DeFi Spoke
  const tx4 = await liquidityHubContract.registerSpoke(
    deFiSpoke.address,
    "Unykorn DeFi Spoke",
    "Permissionless DeFi lending"
  );
  await tx4.wait();
  console.log("✅ Registered DeFiSpoke");

  console.log("\n📋 Configuring Spoke parameters...");

  // Configure Celtic Spoke liquidation parameters
  const tx5 = await celticSpokeContract.updateLiquidationBonus(10500); // 5% bonus (10500 basis points)
  await tx5.wait();
  console.log("✅ Configured CelticSpoke liquidation parameters");

  // Configure DeFi Spoke liquidation parameters
  const tx6 = await deFiSpokeContract.updateLiquidationBonus(11000); // 10% bonus (11000 basis points)
  await tx6.wait();
  console.log("✅ Configured DeFiSpoke liquidation parameters");

  console.log("\n✅ Spoke initialization complete!");
  console.log("CelticSpoke (PERMISSIONED):", celticSpoke.address);
  console.log("  - Credit Line: $10M USDC");
  console.log("  - Liquidation Bonus: 5%");
  console.log("DeFiSpoke (PERMISSIONLESS):", deFiSpoke.address);
  console.log("  - Credit Line: $5M USDC");
  console.log("  - Liquidation Bonus: 10%");
  console.log("\n💡 Next: Register assets via AssetRegistry");
  console.log("💡 Next: Submit PoF attestations");
  console.log("💡 Next: Add KYC users to ComplianceRegistry");
};

export default func;
func.tags = ["Configuration", "Initialization"];
func.dependencies = ["Governance"];
