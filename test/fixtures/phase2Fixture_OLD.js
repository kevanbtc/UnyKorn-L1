const { ethers, upgrades } = require("hardhat");

/**
 * Phase 2 Unified Deployment Fixture
 * 
 * This fixture deploys the COMPLETE Unykorn RWA protocol using correct patterns:
 * - Upgradeable contracts: deployProxy() with initialize()
 * - Non-upgradeable contracts: deploy() with constructor args
 * 
 * USE THIS as the single source of truth for all Phase 2 tests.
 */
async function deployPhase2Fixture() {
  const [owner, admin, treasury, user1, user2, user3] = await ethers.getSigners();

  // ========================================
  // UPGRADEABLE CONTRACTS (use deployProxy)
  // ========================================

  // Deploy ComplianceRegistry (upgradeable)
  const ComplianceRegistry = await ethers.getContractFactory("ComplianceRegistry");
  const compliance = await upgrades.deployProxy(
    ComplianceRegistry,
    [], // ComplianceRegistry.initialize() takes no args - admin set via _grantRole
    { initializer: "initialize" }
  );
  await compliance.waitForDeployment();

  // Deploy VaultProofNFT (upgradeable)
  const VaultProofNFT = await ethers.getContractFactory("VaultProofNFT");
  const vaultNFT = await upgrades.deployProxy(
    VaultProofNFT,
    [], // VaultProofNFT.initialize() takes no args - compliance set via setter
    { initializer: "initialize" }
  );
  await vaultNFT.waitForDeployment();

  // Set compliance registry on VaultProofNFT
  await vaultNFT.connect(owner).setComplianceRegistry(await compliance.getAddress());

  // Deploy FractionalRWA (upgradeable)
  const FractionalRWA = await ethers.getContractFactory("FractionalRWA");
  const fractional = await upgrades.deployProxy(
    FractionalRWA,
    [], // FractionalRWA.initialize() takes no args - set via setters
    { initializer: "initialize" }
  );
  await fractional.waitForDeployment();

  // ========================================
  // NON-UPGRADEABLE CONTRACTS (use deploy)
  // ========================================

  // Deploy UnyUSDStablecoin (non-upgradeable)
  const UnyUSDStablecoin = await ethers.getContractFactory("UnyUSDStablecoin");
  const stablecoin = await UnyUSDStablecoin.deploy(admin.address);
  await stablecoin.waitForDeployment();

  // Deploy CollateralManager (non-upgradeable, 2-arg constructor)
  const CollateralManager = await ethers.getContractFactory("CollateralManager");
  const collateralManager = await CollateralManager.deploy(admin.address, treasury.address);
  await collateralManager.waitForDeployment();

  // Use Phase 2 setter pattern for CollateralManager
  await collateralManager.connect(admin).setAssetNFT(await vaultNFT.getAddress());
  await collateralManager.connect(admin).setComplianceRegistry(await compliance.getAddress());
  await collateralManager.connect(admin).setStablecoin(await stablecoin.getAddress());

  // Deploy SystemConfig (non-upgradeable)
  const SystemConfig = await ethers.getContractFactory("SystemConfig");
  const systemConfig = await SystemConfig.deploy(
    admin.address,
    await vaultNFT.getAddress(),
    await compliance.getAddress(),
    await collateralManager.getAddress(),
    await stablecoin.getAddress(),
    await fractional.getAddress()
  );
  await systemConfig.waitForDeployment();

  // ========================================
  // ROLE SETUP
  // ========================================

  const VAULT_ROLE = ethers.keccak256(ethers.toUtf8Bytes("VAULT_ROLE"));
  const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
  const ADMIN_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ADMIN_ROLE"));

  // Grant VAULT_ROLE to CollateralManager and FractionalRWA
  await vaultNFT.connect(owner).grantRole(VAULT_ROLE, await collateralManager.getAddress());
  await vaultNFT.connect(owner).grantRole(VAULT_ROLE, await fractional.getAddress());

  // Grant MINTER_ROLE to CollateralManager
  await stablecoin.connect(admin).grantRole(MINTER_ROLE, await collateralManager.getAddress());

  // Set dependencies on FractionalRWA
  await fractional.connect(owner).setAssetNFT(await vaultNFT.getAddress());
  await fractional.connect(owner).setComplianceRegistry(await compliance.getAddress());

  // ========================================
  // PROTOCOL ACTIVATION
  // ========================================

  await systemConfig.connect(admin).activateProtocol();

  return {
    // Contracts
    vaultNFT,
    compliance,
    stablecoin,
    collateralManager,
    fractional,
    systemConfig,
    // Signers
    owner,
    admin,
    treasury,
    user1,
    user2,
    user3,
    // Roles
    VAULT_ROLE,
    MINTER_ROLE,
    ADMIN_ROLE
  };
}

/**
 * Minimal fixture for tests that only need compliance
 */
async function deployComplianceOnlyFixture() {
  const [owner, admin, user1, user2] = await ethers.getSigners();

  const ComplianceRegistry = await ethers.getContractFactory("ComplianceRegistry");
  const compliance = await upgrades.deployProxy(
    ComplianceRegistry,
    [],
    { initializer: "initialize" }
  );
  await compliance.waitForDeployment();

  return { compliance, owner, admin, user1, user2 };
}

/**
 * Minimal fixture for stablecoin-only tests
 */
async function deployStablecoinOnlyFixture() {
  const [owner, admin, minter, user1, user2] = await ethers.getSigners();

  const UnyUSDStablecoin = await ethers.getContractFactory("UnyUSDStablecoin");
  const stablecoin = await UnyUSDStablecoin.deploy(admin.address);
  await stablecoin.waitForDeployment();

  const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
  await stablecoin.connect(admin).grantRole(MINTER_ROLE, minter.address);

  return { stablecoin, owner, admin, minter, user1, user2, MINTER_ROLE };
}

module.exports = {
  deployPhase2Fixture,
  deployComplianceOnlyFixture,
  deployStablecoinOnlyFixture
};
