const hre = require("hardhat");

async function deploy(deployerSigner, treasuryAddress) {
  const UnyUSDStablecoin = await hre.ethers.getContractFactory("UnyUSDStablecoin", deployerSigner);
  
  const stablecoin = await UnyUSDStablecoin.deploy(deployerSigner.address, treasuryAddress);
  await stablecoin.waitForDeployment();
  
  const address = await stablecoin.getAddress();
  const deployTx = stablecoin.deploymentTransaction();
  const receipt = await deployTx.wait();
  
  return {
    name: "UnyUSDStablecoin",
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
      console.log("UnyUSDStablecoin deployed:", result.address);
      process.exit(0);
    })
    .catch((error) => {
      console.error(error);
      process.exit(1);
    });
}
