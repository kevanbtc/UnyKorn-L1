const hre = require("hardhat");

async function deploy(deployerSigner) {
  const SystemConfig = await hre.ethers.getContractFactory("SystemConfig", deployerSigner);
  
  console.log("   Deploying with version: 1.0.0");
  const systemConfig = await SystemConfig.deploy(deployerSigner.address, "1.0.0");
  await systemConfig.waitForDeployment();
  
  const address = await systemConfig.getAddress();
  const deployTx = systemConfig.deploymentTransaction();
  const receipt = await deployTx.wait();
  
  return {
    name: "SystemConfig",
    address,
    deployer: deployerSigner.address,
    gasUsed: receipt.gasUsed,
    blockNumber: receipt.blockNumber,
    transactionHash: receipt.hash,
  };
}

module.exports = { deploy };

if (require.main === module) {
  deploy()
    .then((result) => {
      console.log("SystemConfig deployed:", result.address);
      process.exit(0);
    })
    .catch((error) => {
      console.error(error);
      process.exit(1);
    });
}
