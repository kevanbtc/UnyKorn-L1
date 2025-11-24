const hre = require("hardhat");

async function wire(
  systemConfigAddress,
  vaultNFTAddress,
  complianceAddress,
  collateralAddress,
  stablecoinAddress,
  fractionalAddress,
  oracleAddress,
  treasuryAddress,
  notaryAddress,
  liquidatorAddress
) {
  const [signer] = await hre.ethers.getSigners();
  const SystemConfig = await hre.ethers.getContractAt("SystemConfig", systemConfigAddress, signer);
  
  let totalGas = 0n;
  
  // Register core modules
  console.log("   → Registering core modules...");
  const tx1 = await SystemConfig.registerCoreModules(
    vaultNFTAddress,
    complianceAddress,
    collateralAddress,
    stablecoinAddress,
    fractionalAddress
  );
  const receipt1 = await tx1.wait();
  totalGas += receipt1.gasUsed;
  console.log("      ✅ Core modules registered (gas:", receipt1.gasUsed.toString(), ")");
  
  // Register support services
  console.log("   → Registering support services...");
  const tx2 = await SystemConfig.registerSupportServices(
    oracleAddress,
    treasuryAddress,
    notaryAddress,
    liquidatorAddress
  );
  const receipt2 = await tx2.wait();
  totalGas += receipt2.gasUsed;
  console.log("      ✅ Support services registered (gas:", receipt2.gasUsed.toString(), ")");
  
  // Activate protocol
  console.log("   → Activating protocol...");
  const tx3 = await SystemConfig.activateProtocol();
  const receipt3 = await tx3.wait();
  totalGas += receipt3.gasUsed;
  console.log("      ✅ Protocol activated (gas:", receipt3.gasUsed.toString(), ")");
  
  // Set ComplianceRegistry on VaultProofNFT
  console.log("   → Configuring VaultProofNFT...");
  const VaultNFT = await hre.ethers.getContractAt("VaultProofNFT", vaultNFTAddress, signer);
  const tx4 = await VaultNFT.setComplianceRegistry(complianceAddress);
  const receipt4 = await tx4.wait();
  totalGas += receipt4.gasUsed;
  console.log("      ✅ VaultProofNFT configured (gas:", receipt4.gasUsed.toString(), ")");
  
  // Set CollateralManager on Stablecoin
  console.log("   → Configuring UnyUSDStablecoin...");
  const Stablecoin = await hre.ethers.getContractAt("UnyUSDStablecoin", stablecoinAddress, signer);
  const tx5 = await Stablecoin.setCollateralManager(collateralAddress);
  const receipt5 = await tx5.wait();
  totalGas += receipt5.gasUsed;
  console.log("      ✅ UnyUSDStablecoin configured (gas:", receipt5.gasUsed.toString(), ")");
  
  // Set ComplianceRegistry on CollateralManager
  console.log("   → Configuring CollateralManager...");
  const Collateral = await hre.ethers.getContractAt("CollateralManager", collateralAddress, signer);
  const tx6 = await Collateral.setComplianceRegistry(complianceAddress);
  const receipt6 = await tx6.wait();
  totalGas += receipt6.gasUsed;
  console.log("      ✅ CollateralManager configured (gas:", receipt6.gasUsed.toString(), ")");
  
  // Set ComplianceRegistry on FractionalRWA
  console.log("   → Configuring FractionalRWA...");
  const Fractional = await hre.ethers.getContractAt("FractionalRWA", fractionalAddress, signer);
  const tx7 = await Fractional.setComplianceRegistry(complianceAddress);
  const receipt7 = await tx7.wait();
  totalGas += receipt7.gasUsed;
  console.log("      ✅ FractionalRWA configured (gas:", receipt7.gasUsed.toString(), ")");
  
  return totalGas;
}

module.exports = { wire };

if (require.main === module) {
  wire()
    .then(() => {
      console.log("SystemConfig wired successfully");
      process.exit(0);
    })
    .catch((error) => {
      console.error(error);
      process.exit(1);
    });
}
