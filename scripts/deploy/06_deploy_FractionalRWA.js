const hre = require("hardhat");

async function deploy(deployerSigner, vaultNFTAddress, complianceAddress) {
  const FractionalRWA = await hre.ethers.getContractFactory("FractionalRWA", deployerSigner);
  
  // Deploy template instance (name/symbol can be customized per asset)
  const fractionalRWA = await FractionalRWA.deploy(
    "Unykorn RWA Shares", // name
    "URWAS",              // symbol
    deployerSigner.address,
    vaultNFTAddress,
    1,                    // assetId (placeholder - will be overridden per deployment)
    1000000n * 10n**18n,  // 1M shares
    true                  // requiresAccreditation
  );
  await fractionalRWA.waitForDeployment();
  
  const address = await fractionalRWA.getAddress();
  const deployTx = fractionalRWA.deploymentTransaction();
  const receipt = await deployTx.wait();
  
  return {
    name: "FractionalRWA",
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
      console.log("FractionalRWA deployed:", result.address);
      process.exit(0);
    })
    .catch((error) => {
      console.error(error);
      process.exit(1);
    });
}
