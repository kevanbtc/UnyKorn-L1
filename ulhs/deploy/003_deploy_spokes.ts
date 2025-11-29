import { HardhatRuntimeEnvironment } from "hardhat/types";
import { DeployFunction } from "hardhat-deploy/types";
import { ethers } from "hardhat";

const func: DeployFunction = async function (hre: HardhatRuntimeEnvironment) {
  const { deployments, getNamedAccounts } = hre;
  const { deploy, get } = deployments;
  const { deployer } = await getNamedAccounts();

  console.log("\n🗣️ Deploying SpokeBase (Celtic - PERMISSIONED)...");

  // Get deployed contracts
  const complianceRegistry = await get("ComplianceRegistry");

  // Deploy Celtic Spoke (PERMISSIONED mode for institutional clients)
  const celticSpoke = await deploy("CelticSpoke", {
    contract: "SpokeBase",
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [
            "Celtic Spoke",
            "celtic.unykorn",
            deployer,
            ethers.ZeroAddress, // Oracle manager (to be set later)
            complianceRegistry.address,
            1, // AccessMode.PERMISSIONED
          ],
        },
      },
    },
    log: true,
  });
  console.log("✅ CelticSpoke deployed:", celticSpoke.address);

  console.log("\n🌐 Deploying SpokeBase (DeFi - PERMISSIONLESS)...");

  // Deploy DeFi Spoke (PERMISSIONLESS mode for retail)
  const deFiSpoke = await deploy("DeFiSpoke", {
    contract: "SpokeBase",
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [
            "Unykorn DeFi Spoke",
            "defi.unykorn",
            deployer,
            ethers.ZeroAddress, // Oracle manager (to be set later)
            complianceRegistry.address,
            0, // AccessMode.PERMISSIONLESS
          ],
        },
      },
    },
    log: true,
  });
  console.log("✅ DeFiSpoke deployed:", deFiSpoke.address);

  console.log("\n✅ Spoke deployment complete!");
  console.log("CelticSpoke (PERMISSIONED):", celticSpoke.address);
  console.log("DeFiSpoke (PERMISSIONLESS):", deFiSpoke.address);
};

export default func;
func.tags = ["Spokes", "Core"];
func.dependencies = ["Registries"];
