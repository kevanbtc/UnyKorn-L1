import { HardhatRuntimeEnvironment } from "hardhat/types";
import { DeployFunction } from "hardhat-deploy/types";

const func: DeployFunction = async function (hre: HardhatRuntimeEnvironment) {
  const { deployments, getNamedAccounts } = hre;
  const { deploy, get } = deployments;
  const { deployer, operator } = await getNamedAccounts();

  console.log("\n🎯 Deploying Aave Adapter Contracts...");

  // Get deployed contracts
  const liquidityHub = await get("LiquidityHub");
  const aaveConnector = await get("AaveConnector");

  console.log("\n📊 Deploying AaveAdapter (Interface Compatibility Layer)...");

  // AaveAdapter: Provides Aave v3-style interface that routes to ULHS
  // Enables Aave frontends to interact with Unykorn Liquidity Hub
  const aaveAdapter = await deploy("AaveAdapter", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [
            liquidityHub.address,
            aaveConnector.address,
            operator, // Admin role
          ],
        },
      },
    },
    log: true,
  });
  console.log("✅ AaveAdapter deployed:", aaveAdapter.address);

  console.log("\n🔮 Deploying HubCreditOracle (Credit Line Tracking)...");

  // HubCreditOracle: Tracks credit utilization across all Hubs
  // Provides real-time liquidity availability for Spokes
  const hubCreditOracle = await deploy("HubCreditOracle", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [
            liquidityHub.address,
            operator, // Oracle updater role
          ],
        },
      },
    },
    log: true,
  });
  console.log("✅ HubCreditOracle deployed:", hubCreditOracle.address);

  console.log("\n🌉 Deploying AaveCrossLiquidityBridge (Bidirectional Bridge)...");

  // AaveCrossLiquidityBridge: Enables liquidity flow between ULHS and Aave
  // - Pull: Borrow from Aave into Unykorn Hub
  // - Push: Supply Unykorn assets to Aave
  // - Arbitrage: Flash loan between systems
  const aaveBridge = await deploy("AaveCrossLiquidityBridge", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [
            liquidityHub.address,
            aaveConnector.address,
            operator, // Bridge operator
          ],
        },
      },
    },
    log: true,
  });
  console.log("✅ AaveCrossLiquidityBridge deployed:", aaveBridge.address);

  console.log("\n✅ Aave adapter deployment complete!");
  console.log("AaveAdapter (Compatibility Layer):", aaveAdapter.address);
  console.log("HubCreditOracle (Credit Tracking):", hubCreditOracle.address);
  console.log("AaveCrossLiquidityBridge (Liquidity Flow):", aaveBridge.address);
  console.log("\n💡 Next: Configure Aave markets and credit lines");
  console.log("💡 Next: Enable flash loan routes via bridge");
};

export default func;
func.tags = ["Adapters", "Aave"];
func.dependencies = ["Connectors"];
