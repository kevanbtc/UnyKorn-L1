/**
 * Phase 2 Unified Test Fixture
 * ALL contracts use regular deploy() with constructor args (NO upgradeable proxies)
 */

const { ethers } = require("hardhat");

/**
 * Deploy complete Phase 2 protocol with all contracts
 */
async function deployPhase2Fixture() {
  const [owner, admin, treasury, user1, user2, user3] = await ethers.getSigners();

  // =================================================================
  // DEPLOY ALL CONTRACTS (ALL USE REGULAR CONSTRUCTORS)
  // =================================================================

  // 1. Deploy ComplianceRegistry
  console.log("Deploying ComplianceRegistry...");
  const ComplianceRegistry = await ethers.getContractFactory("ComplianceRegistry");
  const compliance = await ComplianceRegistry.deploy(admin.address);
  await compliance.waitForDeployment();
  const complianceAddress = await compliance.getAddress();
  console.log(`✅ ComplianceRegistry deployed at: ${complianceAddress}`);

  // 2. Deploy VaultProofNFT
  console.log("Deploying VaultProofNFT...");
  const VaultProofNFT = await ethers.getContractFactory("VaultProofNFT");
  const vaultNFT = await VaultProofNFT.deploy(
    "Unykorn Vault Proof",
    "UVAULT",
    "https://api.unykorn.org/vault/"
  );
  await vaultNFT.waitForDeployment();
  const vaultNFTAddress = await vaultNFT.getAddress();
  console.log(`✅ VaultProofNFT deployed at: ${vaultNFTAddress}`);

  // Set compliance registry on VaultProofNFT
  await vaultNFT.connect(owner).setComplianceRegistry(complianceAddress);

  // Setup admin compliance (needed for vault minting)
  // Admin already has COMPLIANCE_ROLE from constructor, just add profile
  await compliance.connect(admin).updateProfile(
    admin.address,
    "0x5553", // US jurisdiction
    ethers.keccak256(ethers.toUtf8Bytes("kyc-admin")),
    true // accredited
  );

  // 3. Deploy CollateralManager
  console.log("Deploying CollateralManager...");
  const CollateralManager = await ethers.getContractFactory("CollateralManager");
  const collateralManager = await CollateralManager.deploy(admin.address, treasury.address);
  await collateralManager.waitForDeployment();
  const collateralAddress = await collateralManager.getAddress();
  console.log(`✅ CollateralManager deployed at: ${collateralAddress}`);

  // 4. Deploy UnyUSDStablecoin
  console.log("Deploying UnyUSDStablecoin...");
  const UnyUSDStablecoin = await ethers.getContractFactory("UnyUSDStablecoin");
  const stablecoin = await UnyUSDStablecoin.deploy(admin.address, treasury.address);
  await stablecoin.waitForDeployment();
  const stablecoinAddress = await stablecoin.getAddress();
  console.log(`✅ UnyUSDStablecoin deployed at: ${stablecoinAddress}`);

  // 5. Create a vault NFT first (needed for FractionalRWA constructor)
  // Grant owner NOTARY_ROLE to mint vaults
  const NOTARY_ROLE = ethers.keccak256(ethers.toUtf8Bytes("NOTARY_ROLE"));
  await vaultNFT.connect(owner).grantRole(NOTARY_ROLE, owner.address);
  
  // Mint vault #1 with test RWA using mintSimple
  await vaultNFT.connect(owner).mintSimple(
    admin.address, // to
    "gold-bar", // assetType
    ethers.parseEther("1000000"), // 1M USD value
    ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmTest123")), // proofDigest
    "0x5553" // US jurisdiction
  );
  
  // Deploy FractionalRWA (references vault #1)
  console.log("Deploying FractionalRWA...");
  const FractionalRWA = await ethers.getContractFactory("FractionalRWA");
  const fractional = await FractionalRWA.deploy(
    "Unykorn Fractional RWA",
    "URWA",
    admin.address,
    vaultNFTAddress,
    1, // assetId (vault #1 we just minted)
    1000000n * 10n ** 18n, // 1M shares
    false // requiresAccreditation
  );
  await fractional.waitForDeployment();
  const fractionalAddress = await fractional.getAddress();
  console.log(`✅ FractionalRWA deployed at: ${fractionalAddress}`);

  // 6. Deploy SystemConfig
  console.log("Deploying SystemConfig...");
  const SystemConfig = await ethers.getContractFactory("SystemConfig");
  const systemConfig = await SystemConfig.deploy(admin.address, "1.0.0");
  await systemConfig.waitForDeployment();
  const systemConfigAddress = await systemConfig.getAddress();
  console.log(`✅ SystemConfig deployed at: ${systemConfigAddress}`);

  // =================================================================
  // CONFIGURE RELATIONSHIPS
  // =================================================================

  // Set CollateralManager as VaultNFT minter
  const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
  await vaultNFT.connect(owner).grantRole(MINTER_ROLE, collateralAddress);

  // Set compliance registry on FractionalRWA
  await fractional.connect(owner).setComplianceRegistry(complianceAddress);

  // Set CollateralManager on FractionalRWA
  await fractional.connect(owner).setCollateralManager(collateralAddress);

  // Add FractionalRWA to CollateralManager's token whitelist
  await collateralManager.connect(admin).whitelistToken(fractionalAddress);

  // Register contracts in SystemConfig
  await systemConfig.connect(admin).setContract("VaultProofNFT", vaultNFTAddress);
  await systemConfig.connect(admin).setContract("ComplianceRegistry", complianceAddress);
  await systemConfig.connect(admin).setContract("CollateralManager", collateralAddress);
  await systemConfig.connect(admin).setContract("UnyUSDStablecoin", stablecoinAddress);
  await systemConfig.connect(admin).setContract("FractionalRWA", fractionalAddress);

  console.log("✅ Phase 2 protocol deployment complete!");

  return {
    owner,
    admin,
    treasury,
    user1,
    user2,
    user3,
    compliance,
    vaultNFT,
    collateralManager,
    stablecoin,
    fractional,
    systemConfig,
  };
}

/**
 * Deploy minimal fixture with just ComplianceRegistry
 */
async function deployComplianceOnlyFixture() {
  const [owner, admin, user1, user2] = await ethers.getSigners();

  const ComplianceRegistry = await ethers.getContractFactory("ComplianceRegistry");
  const compliance = await ComplianceRegistry.deploy(admin.address);
  await compliance.waitForDeployment();

  return {
    owner,
    admin,
    user1,
    user2,
    compliance,
  };
}

/**
 * Deploy minimal fixture with just UnyUSDStablecoin
 */
async function deployStablecoinOnlyFixture() {
  const [owner, admin, treasury, user1, user2] = await ethers.getSigners();

  const UnyUSDStablecoin = await ethers.getContractFactory("UnyUSDStablecoin");
  const stablecoin = await UnyUSDStablecoin.deploy(admin.address, treasury.address);
  await stablecoin.waitForDeployment();

  return {
    owner,
    admin,
    treasury,
    user1,
    user2,
    stablecoin,
  };
}

module.exports = {
  deployPhase2Fixture,
  deployComplianceOnlyFixture,
  deployStablecoinOnlyFixture,
};
