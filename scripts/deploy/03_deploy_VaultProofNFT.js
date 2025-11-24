const hre = require("hardhat");

async function deploy(deployerSigner, complianceRegistryAddress) {
  const VaultProofNFT = await hre.ethers.getContractFactory("VaultProofNFT", deployerSigner);
  
  const vaultProofNFT = await VaultProofNFT.deploy(deployerSigner.address, complianceRegistryAddress);
  await vaultProofNFT.waitForDeployment();
  
  const address = await vaultProofNFT.getAddress();
  const deployTx = vaultProofNFT.deploymentTransaction();
  const receipt = await deployTx.wait();
  
  return {
    name: "VaultProofNFT",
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
      console.log("VaultProofNFT deployed:", result.address);
      process.exit(0);
    })
    .catch((error) => {
      console.error(error);
      process.exit(1);
    });
}
