/**
 * ═══════════════════════════════════════════════════════════════════════════
 * PHASE 2 UNIFIED TEST FIXTURE - TRUTH-BASED ARCHITECTURE
 * ═══════════════════════════════════════════════════════════════════════════
 * 
 * ALL contracts use regular constructors (NO upgradeable proxies)
 * ALL compliance must be satisfied BEFORE any vault operations
 * ALL roles granted by constructors are NEVER re-granted
 * ALL dependencies wired in correct order: Compliance → Vault → Everything
 * 
 * This fixture reflects the actual on-chain reality of the RWA protocol.
 */

const { ethers } = require("hardhat");

/**
 * Deploy complete Phase 2 protocol with proper dependency ordering
 */
async function deployPhase2Fixture() {
  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 0: GET SIGNERS
  // ═══════════════════════════════════════════════════════════════════════════
  const [owner, admin, treasury, user1, user2, user3] = await ethers.getSigners();

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 1: DEPLOY COMPLIANCE REGISTRY (FOUNDATION LAYER)
  // ═══════════════════════════════════════════════════════════════════════════
  const ComplianceRegistry = await ethers.getContractFactory("ComplianceRegistry");
  const compliance = await ComplianceRegistry.deploy(admin.address);
  await compliance.waitForDeployment();
  const complianceAddress = await compliance.getAddress();

  // Admin gets ADMIN_ROLE + COMPLIANCE_ROLE from constructor automatically
  // DO NOT re-grant these roles - will throw RoleAlreadyGranted

  // Setup compliance profiles for all test accounts
  // This MUST happen before any vault operations
  await compliance.connect(admin).updateProfile(
    owner.address,
    "0x5553", // US jurisdiction
    ethers.keccak256(ethers.toUtf8Bytes("kyc-owner")),
    true // accredited
  );

  await compliance.connect(admin).updateProfile(
    admin.address,
    "0x5553",
    ethers.keccak256(ethers.toUtf8Bytes("kyc-admin")),
    true
  );

  await compliance.connect(admin).updateProfile(
    treasury.address,
    "0x5553",
    ethers.keccak256(ethers.toUtf8Bytes("kyc-treasury")),
    true
  );

  await compliance.connect(admin).updateProfile(
    user1.address,
    "0x5553",
    ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")),
    true
  );

  await compliance.connect(admin).updateProfile(
    user2.address,
    "0x5553",
    ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")),
    false // not accredited
  );

  await compliance.connect(admin).updateProfile(
    user3.address,
    "0x5553",
    ethers.keccak256(ethers.toUtf8Bytes("kyc-user3")),
    true
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 2: DEPLOY VAULT NFT (PROOF-OF-FUNDS LAYER)
  // ═══════════════════════════════════════════════════════════════════════════
  const VaultProofNFT = await ethers.getContractFactory("VaultProofNFT");
  const vaultNFT = await VaultProofNFT.deploy(
    "Unykorn Vault Proof",
    "UVAULT",
    "https://api.unykorn.org/vault/"
  );
  await vaultNFT.waitForDeployment();
  const vaultNFTAddress = await vaultNFT.getAddress();

  // Owner gets ADMIN_ROLE + MINTER_ROLE + PAUSER_ROLE from constructor (msg.sender)
  // Set compliance registry (required before any minting)
  await vaultNFT.connect(owner).setComplianceRegistry(complianceAddress);

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 3: DEPLOY COLLATERAL MANAGER
  // ═══════════════════════════════════════════════════════════════════════════
  const CollateralManager = await ethers.getContractFactory("CollateralManager");
  const collateralManager = await CollateralManager.deploy(
    admin.address,
    treasury.address
  );
  await collateralManager.waitForDeployment();
  const collateralAddress = await collateralManager.getAddress();

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 4: DEPLOY STABLECOIN
  // ═══════════════════════════════════════════════════════════════════════════
  const UnyUSDStablecoin = await ethers.getContractFactory("UnyUSDStablecoin");
  const stablecoin = await UnyUSDStablecoin.deploy(
    admin.address,
    treasury.address
  );
  await stablecoin.waitForDeployment();
  const stablecoinAddress = await stablecoin.getAddress();

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 5: WIRE COLLATERAL MANAGER ↔ VAULT NFT ↔ STABLECOIN
  // ═══════════════════════════════════════════════════════════════════════════
  // Bidirectional wiring:
  // - CollateralManager needs references to assetNFT, compliance, stablecoin
  // - VaultNFT needs reference to CollateralManager (grants MINTER_ROLE)
  // - Stablecoin needs reference to CollateralManager (grants MINTER_ROLE)
  
  // Set references ON CollateralManager
  await collateralManager.connect(admin).setAssetNFT(vaultNFTAddress);
  await collateralManager.connect(admin).setComplianceRegistry(complianceAddress);
  await collateralManager.connect(admin).setStablecoin(stablecoinAddress);
  
  // Set CollateralManager reference ON VaultNFT (grants MINTER_ROLE automatically)
  await vaultNFT.connect(owner).setCollateralManager(collateralAddress);

  // Set CollateralManager reference ON Stablecoin (grants MINTER_ROLE automatically)
  await stablecoin.connect(admin).setCollateralManager(collateralAddress);

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 6: MINT INITIAL VAULT (NEEDED FOR FRACTIONAL RWA)
  // ═══════════════════════════════════════════════════════════════════════════
  // Now that compliance is set up, we can mint a vault
  // Owner has MINTER_ROLE, and owner is compliant
  await vaultNFT.connect(owner).mintSimple(
    owner.address, // to (must be compliant)
    "gold-bar-test", // assetType
    ethers.parseEther("1000000"), // 1M USD valuation
    ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmTestVault001")), // proofDigest
    "0x5553" // US jurisdiction
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 7: DEPLOY FRACTIONAL RWA (REQUIRES VAULT #1 TO EXIST)
  // ═══════════════════════════════════════════════════════════════════════════
  const FractionalRWA = await ethers.getContractFactory("FractionalRWA");
  const fractional = await FractionalRWA.deploy(
    "Unykorn Fractional RWA",
    "URWA",
    admin.address,
    vaultNFTAddress,
    1, // assetId (vault #1 we just minted)
    ethers.parseEther("1000000"), // 1M shares
    false // requiresAccreditation
  );
  await fractional.waitForDeployment();
  const fractionalAddress = await fractional.getAddress();

  // Set compliance registry and collateral manager on FractionalRWA
  // (Must use admin signer - constructor grants ADMIN_ROLE to admin parameter, not msg.sender)
  await fractional.connect(admin).setComplianceRegistry(complianceAddress);
  
  // Set CollateralManager reference on FractionalRWA (if method exists)
  // Some contracts may not have this method, so we check first
  if (fractional.setCollateralManager) {
    await fractional.connect(admin).setCollateralManager(collateralAddress);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 8: DEPLOY SYSTEM CONFIG (REGISTRY LAYER)
  // ═══════════════════════════════════════════════════════════════════════════
  const SystemConfig = await ethers.getContractFactory("SystemConfig");
  const systemConfig = await SystemConfig.deploy(
    admin.address,
    "1.0.0" // version
  );
  await systemConfig.waitForDeployment();
  const systemConfigAddress = await systemConfig.getAddress();

  // Register core modules in SystemConfig
  // registerCoreModules(vaultNFT, compliance, collateral, stablecoin, fractionalRWA)
  await systemConfig.connect(admin).registerCoreModules(
    vaultNFTAddress,
    complianceAddress,
    collateralAddress,
    stablecoinAddress,
    fractionalAddress
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // RETURN FULLY WIRED PROTOCOL
  // ═══════════════════════════════════════════════════════════════════════════
  return {
    // Signers
    owner,
    admin,
    treasury,
    user1,
    user2,
    user3,
    // Contracts
    compliance,
    vaultNFT,
    collateralManager,
    stablecoin,
    fractional,
    systemConfig,
    // Addresses (for convenience)
    complianceAddress,
    vaultNFTAddress,
    collateralAddress,
    stablecoinAddress,
    fractionalAddress,
    systemConfigAddress,
  };
}

/**
 * Deploy minimal fixture with just ComplianceRegistry
 * Used by compliance-only tests
 */
async function deployComplianceOnlyFixture() {
  const [owner, admin, user1, user2] = await ethers.getSigners();

  const ComplianceRegistry = await ethers.getContractFactory("ComplianceRegistry");
  const compliance = await ComplianceRegistry.deploy(admin.address);
  await compliance.waitForDeployment();

  // Setup basic compliance for test users
  await compliance.connect(admin).updateProfile(
    user1.address,
    "0x5553",
    ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")),
    true
  );

  await compliance.connect(admin).updateProfile(
    user2.address,
    "0x5553",
    ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")),
    false
  );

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
 * Used by stablecoin-only tests
 */
async function deployStablecoinOnlyFixture() {
  const [owner, admin, treasury, minter, user1, user2] = await ethers.getSigners();

  const UnyUSDStablecoin = await ethers.getContractFactory("UnyUSDStablecoin");
  const stablecoin = await UnyUSDStablecoin.deploy(
    admin.address,
    treasury.address
  );
  await stablecoin.waitForDeployment();

  // Grant MINTER_ROLE to minter signer
  const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
  await stablecoin.connect(admin).grantRole(MINTER_ROLE, minter.address);

  return {
    owner,
    admin,
    treasury,
    minter,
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
