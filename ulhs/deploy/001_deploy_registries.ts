import { HardhatRuntimeEnvironment } from "hardhat/types";
import { DeployFunction } from "hardhat-deploy/types";

const func: DeployFunction = async function (hre: HardhatRuntimeEnvironment) {
  const { deployments, getNamedAccounts } = hre;
  const { deploy } = deployments;
  const { deployer } = await getNamedAccounts();

  console.log("\n📦 Deploying ULHS Registries...");
  console.log("Deployer:", deployer);

  // Deploy HubRegistry
  const hubRegistry = await deploy("HubRegistry", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [deployer],
        },
      },
    },
    log: true,
  });
  console.log("✅ HubRegistry deployed:", hubRegistry.address);

  // Deploy AssetRegistry
  const assetRegistry = await deploy("AssetRegistry", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [deployer],
        },
      },
    },
    log: true,
  });
  console.log("✅ AssetRegistry deployed:", assetRegistry.address);

  // Deploy ProofOfFundsRegistry
  const pofRegistry = await deploy("ProofOfFundsRegistry", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [deployer],
        },
      },
    },
    log: true,
  });
  console.log("✅ ProofOfFundsRegistry deployed:", pofRegistry.address);

  // Deploy ComplianceRegistry
  const complianceRegistry = await deploy("ComplianceRegistry", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [deployer],
        },
      },
    },
    log: true,
  });
  console.log("✅ ComplianceRegistry deployed:", complianceRegistry.address);

  console.log("\n✅ All registries deployed successfully!");
};

export default func;
func.tags = ["Registries", "Core"];
