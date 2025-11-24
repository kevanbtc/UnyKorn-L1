const hre = require("hardhat");

async function deploy(deployerSigner) {
  const ComplianceRegistry = await hre.ethers.getContractFactory("ComplianceRegistry", deployerSigner);
  
  const complianceRegistry = await ComplianceRegistry.deploy(deployerSigner.address);
  await complianceRegistry.waitForDeployment();
  
  const address = await complianceRegistry.getAddress();
  const deployTx = complianceRegistry.deploymentTransaction();
  const receipt = await deployTx.wait();
  
  return {
    name: "ComplianceRegistry",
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
      console.log("ComplianceRegistry deployed:", result.address);
      process.exit(0);
    })
    .catch((error) => {
      console.error(error);
      process.exit(1);
    });
}
