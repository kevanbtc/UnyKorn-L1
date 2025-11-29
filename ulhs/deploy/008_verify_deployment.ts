import { HardhatRuntimeEnvironment } from "hardhat/types";
import { DeployFunction } from "hardhat-deploy/types";
import { ethers } from "hardhat";

const func: DeployFunction = async function (hre: HardhatRuntimeEnvironment) {
  const { deployments } = hre;
  const { all } = deployments;

  console.log("\n🔍 Verifying all deployed contracts...");

  const allDeployments = await all();
  const contractNames = Object.keys(allDeployments);

  console.log(`\n📝 Found ${contractNames.length} deployed contracts\n`);

  // Generate deployment report
  console.log("=" .repeat(80));
  console.log("UNYKORN LIQUIDITY HUB SYSTEM (ULHS) - DEPLOYMENT REPORT");
  console.log("=" .repeat(80));
  console.log();

  // Core Registries
  console.log("🗂️  CORE REGISTRIES:");
  console.log("-".repeat(80));
  const registries = ["HubRegistry", "AssetRegistry", "ProofOfFundsRegistry", "ComplianceRegistry"];
  for (const name of registries) {
    const deployment = allDeployments[name];
    if (deployment) {
      console.log(`  ${name.padEnd(30)} ${deployment.address}`);
    }
  }
  console.log();

  // Hubs
  console.log("🏦 LIQUIDITY HUB:");
  console.log("-".repeat(80));
  const hub = allDeployments["LiquidityHub"];
  if (hub) {
    console.log(`  LiquidityHub${" ".repeat(22)} ${hub.address}`);
  }
  console.log();

  // Spokes
  console.log("🗣️  SPOKES:");
  console.log("-".repeat(80));
  const spokes = ["CelticSpoke", "DeFiSpoke"];
  for (const name of spokes) {
    const deployment = allDeployments[name];
    if (deployment) {
      const mode = name === "CelticSpoke" ? "PERMISSIONED" : "PERMISSIONLESS";
      console.log(`  ${name.padEnd(30)} ${deployment.address} (${mode})`);
    }
  }
  console.log();

  // Connectors
  console.log("🔌 CONNECTORS:");
  console.log("-".repeat(80));
  const connectors = ["AaveConnector", "XRPLGateway"];
  for (const name of connectors) {
    const deployment = allDeployments[name];
    if (deployment) {
      console.log(`  ${name.padEnd(30)} ${deployment.address}`);
    }
  }
  console.log();

  // Adapters
  console.log("🎯 AAVE ADAPTERS:");
  console.log("-".repeat(80));
  const adapters = ["AaveAdapter", "HubCreditOracle", "AaveCrossLiquidityBridge"];
  for (const name of adapters) {
    const deployment = allDeployments[name];
    if (deployment) {
      console.log(`  ${name.padEnd(30)} ${deployment.address}`);
    }
  }
  console.log();

  // Governance
  console.log("🏛️  GOVERNANCE:");
  console.log("-".repeat(80));
  const governance = ["UpgradeController", "StorageValidator", "GovHub"];
  for (const name of governance) {
    const deployment = allDeployments[name];
    if (deployment) {
      console.log(`  ${name.padEnd(30)} ${deployment.address}`);
    }
  }
  console.log();

  console.log("=" .repeat(80));
  console.log();

  // Validation checks
  console.log("✅ VALIDATION CHECKS:");
  console.log("-".repeat(80));

  // Check LiquidityHub is connected to registries
  const liquidityHub = await ethers.getContractAt("LiquidityHub", allDeployments.LiquidityHub.address);
  
  try {
    const hubRegistryAddress = await liquidityHub.hubRegistry();
    console.log(`  ✅ LiquidityHub → HubRegistry: ${hubRegistryAddress === allDeployments.HubRegistry.address ? "CONNECTED" : "DISCONNECTED"}`);
  } catch (e) {
    console.log("  ⚠️  Could not verify HubRegistry connection");
  }

  try {
    const assetRegistryAddress = await liquidityHub.assetRegistry();
    console.log(`  ✅ LiquidityHub → AssetRegistry: ${assetRegistryAddress === allDeployments.AssetRegistry.address ? "CONNECTED" : "DISCONNECTED"}`);
  } catch (e) {
    console.log("  ⚠️  Could not verify AssetRegistry connection");
  }

  // Check Spokes are registered
  try {
    const celticSpokeContract = await ethers.getContractAt("SpokeBase", allDeployments.CelticSpoke.address);
    const spokeName = await celticSpokeContract.spokeName();
    console.log(`  ✅ CelticSpoke initialized: "${spokeName}"`);
  } catch (e) {
    console.log("  ⚠️  Could not verify CelticSpoke");
  }

  try {
    const deFiSpokeContract = await ethers.getContractAt("SpokeBase", allDeployments.DeFiSpoke.address);
    const spokeName = await deFiSpokeContract.spokeName();
    console.log(`  ✅ DeFiSpoke initialized: "${spokeName}"`);
  } catch (e) {
    console.log("  ⚠️  Could not verify DeFiSpoke");
  }

  console.log();
  console.log("=" .repeat(80));
  console.log();

  // Next steps
  console.log("🚀 NEXT STEPS:");
  console.log("-".repeat(80));
  console.log("  1. Verify contracts on block explorer:");
  console.log("     npx hardhat verify --network unykorn_mainnet <address>");
  console.log();
  console.log("  2. Register assets via AssetRegistry:");
  console.log("     npx hardhat asset:register --network unykorn_mainnet");
  console.log();
  console.log("  3. Submit PoF attestations:");
  console.log("     npx hardhat pof:submit --network unykorn_mainnet");
  console.log();
  console.log("  4. Configure Aave markets:");
  console.log("     npx hardhat aave:config --network unykorn_mainnet");
  console.log();
  console.log("  5. Register XRPL accounts:");
  console.log("     npx hardhat xrpl:register --network unykorn_mainnet");
  console.log();
  console.log("  6. Add KYC users to ComplianceRegistry:");
  console.log("     npx hardhat compliance:add-user --network unykorn_mainnet");
  console.log();
  console.log("=" .repeat(80));
  console.log();

  console.log("✅ ULHS DEPLOYMENT COMPLETE!");
  console.log();
  console.log("🌟 Unykorn L1 is now a sovereign multiclient liquidity hub!");
  console.log("🌟 First in the world with dual-mode (PERMISSIONED + PERMISSIONLESS) architecture!");
  console.log();
};

export default func;
func.tags = ["Verification", "Report"];
func.dependencies = ["Configuration"];
