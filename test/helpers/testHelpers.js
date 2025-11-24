const { ethers } = require("hardhat");

/**
 * Test Helpers for RWA Protocol
 * Provides mock data structures matching OpenZeppelin v5 contracts
 */

const ZERO_HASH = ethers.ZeroHash;
const ZERO_ADDRESS = ethers.ZeroAddress;

// Time constants
const ONE_YEAR = 365 * 24 * 60 * 60;
const ONE_MONTH = 30 * 24 * 60 * 60;

// Asset states
const AssetState = {
  INACTIVE: 0,
  ACTIVE: 1,
  LOCKED: 2,
  LIQUIDATING: 3,
  LIQUIDATED: 4
};

// Proof levels
const ProofLevel = {
  NONE: 0,
  BASIC: 1,
  VERIFIED: 2,
  AUDITED: 3
};

/**
 * Create mock RWAAsset struct
 */
async function mockRWAAsset(owner, options = {}) {
  const now = Math.floor(Date.now() / 1000);
  
  return {
    id: options.id || 0,
    owner: owner,
    state: options.state || AssetState.ACTIVE,
    proofLevel: options.proofLevel || ProofLevel.BASIC,
    proofDigest: options.proofDigest || ethers.keccak256(ethers.toUtf8Bytes("proof-" + owner)),
    notarizationDigest: options.notarizationDigest || ZERO_HASH,
    valuationUSD: options.valuationUSD || ethers.parseEther("100000"),
    collateralRatio: options.collateralRatio || 12000, // 120%
    lockedTimestamp: options.lockedTimestamp || 0,
    expiryTimestamp: options.expiryTimestamp || (now + ONE_YEAR),
    jurisdiction: options.jurisdiction || ethers.encodeBytes32String("US").slice(0, 6), // bytes2
    assetType: options.assetType || ethers.encodeBytes32String("GOLD").slice(0, 66) // bytes32
  };
}

/**
 * Create mock ProofOfFunds struct
 */
async function mockProofOfFunds(notary, options = {}) {
  const now = Math.floor(Date.now() / 1000);
  const digest = options.digest || ethers.keccak256(ethers.toUtf8Bytes("proof-" + notary));
  
  return {
    digest: digest,
    notarySignature: options.notarySignature || ethers.keccak256(ethers.toUtf8Bytes("signature")),
    notary: notary,
    timestamp: options.timestamp || now,
    expiry: options.expiry || (now + ONE_YEAR),
    level: options.level || ProofLevel.VERIFIED,
    valuationUSD: options.valuationUSD || ethers.parseEther("100000"),
    validated: options.validated !== undefined ? options.validated : true
  };
}

/**
 * Setup roles for VaultProofNFT tests
 */
async function setupVaultRoles(vault, systemConfig, owner) {
  // Register module in SystemConfig
  await systemConfig.connect(owner).registerModule(
    ethers.encodeBytes32String("VaultProofNFT"),
    await vault.getAddress()
  );
  
  // Grant necessary roles
  const ADMIN_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ADMIN_ROLE"));
  const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
  const NOTARY_ROLE = ethers.keccak256(ethers.toUtf8Bytes("NOTARY_ROLE"));
  
  await vault.connect(owner).grantRole(ADMIN_ROLE, owner.address);
  await vault.connect(owner).grantRole(MINTER_ROLE, owner.address);
  await vault.connect(owner).grantRole(NOTARY_ROLE, owner.address);
  
  // Activate protocol
  await systemConfig.connect(owner).activateProtocol(true);
}

/**
 * Setup roles for CollateralManager tests
 */
async function setupCollateralRoles(collateral, systemConfig, owner, oracle) {
  // Register module
  await systemConfig.connect(owner).registerModule(
    ethers.encodeBytes32String("CollateralManager"),
    await collateral.getAddress()
  );
  
  // Grant roles
  const ADMIN_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ADMIN_ROLE"));
  const ORACLE_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ORACLE_ROLE"));
  const LIQUIDATOR_ROLE = ethers.keccak256(ethers.toUtf8Bytes("LIQUIDATOR_ROLE"));
  
  await collateral.connect(owner).grantRole(ADMIN_ROLE, owner.address);
  await collateral.connect(owner).grantRole(ORACLE_ROLE, oracle.address);
  
  // Activate protocol
  await systemConfig.connect(owner).activateProtocol(true);
}

/**
 * Convert country code to bytes2 hex
 */
function countryToBytes2(code) {
  const encoded = ethers.encodeBytes32String(code);
  return encoded.slice(0, 6); // "0x" + 4 chars = bytes2
}

/**
 * Convert asset type to bytes32
 */
function assetTypeToBytes32(type) {
  return ethers.encodeBytes32String(type);
}

module.exports = {
  ZERO_HASH,
  ZERO_ADDRESS,
  ONE_YEAR,
  ONE_MONTH,
  AssetState,
  ProofLevel,
  mockRWAAsset,
  mockProofOfFunds,
  setupVaultRoles,
  setupCollateralRoles,
  countryToBytes2,
  assetTypeToBytes32
};
