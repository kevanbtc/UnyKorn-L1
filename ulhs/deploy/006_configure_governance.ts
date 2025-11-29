import { HardhatRuntimeEnvironment } from "hardhat/types";
import { DeployFunction } from "hardhat-deploy/types";

const func: DeployFunction = async function (hre: HardhatRuntimeEnvironment) {
  const { deployments, getNamedAccounts } = hre;
  const { deploy, get } = deployments;
  const { deployer, governance } = await getNamedAccounts();

  console.log("\n🏛️ Deploying Governance Infrastructure...");

  // Get deployed contracts
  const liquidityHub = await get("LiquidityHub");
  const hubRegistry = await get("HubRegistry");

  console.log("\n⏰ Deploying UpgradeController (UUPS + Timelock)...");

  // UpgradeController: Manages UUPS upgrades with timelock and governance
  // - Permissioned contracts: Multisig approval
  // - Permissionless contracts: DAO voting
  // - Emergency upgrades: Fast-track with governance override
  const upgradeController = await deploy("UpgradeController", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [
            governance, // Governance address (multisig/DAO)
            2 * 24 * 60 * 60, // 2 day timelock
            deployer, // Emergency admin (for critical fixes)
          ],
        },
      },
    },
    log: true,
  });
  console.log("✅ UpgradeController deployed:", upgradeController.address);

  console.log("\n🔍 Deploying StorageValidator (Upgrade Safety)...");

  // StorageValidator: Validates storage layout before upgrades
  // Prevents storage collision errors that can break proxies
  const storageValidator = await deploy("StorageValidator", {
    from: deployer,
    args: [upgradeController.address],
    log: true,
  });
  console.log("✅ StorageValidator deployed:", storageValidator.address);

  console.log("\n🗳️ Deploying GovHub (Governance Aggregator)...");

  // GovHub: Aggregates governance across permissioned and permissionless systems
  // - Routes multisig votes for institutional Spokes
  // - Routes DAO votes for permissionless Spokes
  // - Provides unified governance interface
  const govHub = await deploy("GovHub", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [
            governance, // Primary governance address
            hubRegistry.address,
            upgradeController.address,
          ],
        },
      },
    },
    log: true,
  });
  console.log("✅ GovHub deployed:", govHub.address);

  console.log("\n🔗 Wiring governance to LiquidityHub...");

  // Grant roles to UpgradeController
  // This would require calling grantRole() on LiquidityHub
  // Defer to post-deployment configuration via tasks

  console.log("\n✅ Governance deployment complete!");
  console.log("UpgradeController:", upgradeController.address);
  console.log("StorageValidator:", storageValidator.address);
  console.log("GovHub:", govHub.address);
  console.log("\n💡 Next: Grant UPGRADER_ROLE to UpgradeController");
  console.log("💡 Next: Configure multisig for permissioned Spokes");
  console.log("💡 Next: Configure DAO voting for permissionless Spokes");
};

export default func;
func.tags = ["Governance", "Upgrades"];
func.dependencies = ["Adapters"];
