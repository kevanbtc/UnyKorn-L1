const hre = require("hardhat");

async function deploy(deployerSigner, vaultNFTAddress, complianceAddress, stablecoinAddress, treasuryAddress) {
  const CollateralManager = await hre.ethers.getContractFactory("CollateralManager", deployerSigner);
  
  const collateralManager = await CollateralManager.deploy(
    deployerSigner.address,
    vaultNFTAddress,
    complianceAddress,
    stablecoinAddress,
    treasuryAddress
  );
  await collateralManager.waitForDeployment();
  
  const address = await collateralManager.getAddress();
  const deployTx = collateralManager.deploymentTransaction();
  const receipt = await deployTx.wait();
  
  return {
    name: "CollateralManager",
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
      console.log("CollateralManager deployed:", result.address);
      process.exit(0);
    })
    .catch((error) => {
      console.error(error);
      process.exit(1);
    });
}
