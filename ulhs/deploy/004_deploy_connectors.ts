import { HardhatRuntimeEnvironment } from "hardhat/types";
import { DeployFunction } from "hardhat-deploy/types";

const func: DeployFunction = async function (hre: HardhatRuntimeEnvironment) {
  const { deployments, getNamedAccounts } = hre;
  const { deploy, get } = deployments;
  const { deployer, operator } = await getNamedAccounts();

  console.log("\n🔌 Deploying AaveConnector...");

  // Get deployed LiquidityHub
  const liquidityHub = await get("LiquidityHub");

  // Deploy AaveConnector (external Aave v3 integration)
  const aaveConnector = await deploy("AaveConnector", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [operator], // Operator will manage Aave market configs
        },
      },
    },
    log: true,
  });
  console.log("✅ AaveConnector deployed:", aaveConnector.address);

  console.log("\n🌉 Deploying XRPLGateway...");

  // Deploy XRPLGateway (XRPL trustline integration)
  const xrplGateway = await deploy("XRPLGateway", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [
            operator, // Admin
            operator, // Oracle role (for submitting trustline proofs)
            3600, // minProofInterval (1 hour)
          ],
        },
      },
    },
    log: true,
  });
  console.log("✅ XRPLGateway deployed:", xrplGateway.address);

  console.log("\n🔗 Wiring connectors to LiquidityHub...");

  // Optional: Configure LiquidityHub to recognize connectors
  // This would require adding connector registry methods to LiquidityHub
  // For now, connectors are standalone and will be manually linked

  console.log("\n✅ Connector deployment complete!");
  console.log("AaveConnector:", aaveConnector.address);
  console.log("XRPLGateway:", xrplGateway.address);
  console.log("\n💡 Next: Configure Aave markets via tasks/aave-tasks.ts");
  console.log("💡 Next: Register XRPL accounts via tasks/xrpl-tasks.ts");
};

export default func;
func.tags = ["Connectors", "Integration"];
func.dependencies = ["LiquidityHub"];
