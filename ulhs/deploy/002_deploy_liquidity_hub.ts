import { HardhatRuntimeEnvironment } from "hardhat/types";
import { DeployFunction } from "hardhat-deploy/types";
import { ethers } from "hardhat";

const func: DeployFunction = async function (hre: HardhatRuntimeEnvironment) {
  const { deployments, getNamedAccounts } = hre;
  const { deploy, get } = deployments;
  const { deployer } = await getNamedAccounts();

  console.log("\n🏦 Deploying LiquidityHub...");

  // Get deployed registries
  const assetRegistry = await get("AssetRegistry");
  const pofRegistry = await get("ProofOfFundsRegistry");
  const complianceRegistry = await get("ComplianceRegistry");

  // Deploy LiquidityHub
  const liquidityHub = await deploy("LiquidityHub", {
    from: deployer,
    proxy: {
      proxyContract: "OpenZeppelinTransparentProxy",
      execute: {
        init: {
          methodName: "initialize",
          args: [
            "Unykorn Liquidity Hub - Stable",
            deployer,
            ethers.parseUnits("100000000", 6), // $100M cap (USDC decimals)
            9, // 0.09% flash loan fee (9 basis points)
          ],
        },
      },
    },
    log: true,
  });
  console.log("✅ LiquidityHub deployed:", liquidityHub.address);

  // Register Hub in HubRegistry
  const hubRegistry = await ethers.getContractAt(
    "HubRegistry",
    (await get("HubRegistry")).address
  );

  console.log("\n📝 Registering Hub in HubRegistry...");
  const tx = await hubRegistry.registerHub(
    liquidityHub.address,
    "ULH-Stable",
    "Institutional Stablecoin Pool"
  );
  await tx.wait();
  console.log("✅ Hub registered in HubRegistry");

  console.log("\n✅ LiquidityHub deployment complete!");
  console.log("Hub Address:", liquidityHub.address);
  console.log("AssetRegistry:", assetRegistry.address);
  console.log("ProofOfFundsRegistry:", pofRegistry.address);
  console.log("ComplianceRegistry:", complianceRegistry.address);
};

export default func;
func.tags = ["LiquidityHub", "Core"];
func.dependencies = ["Registries"];
