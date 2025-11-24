const fs = require('fs');
const path = require('path');

// Read the vault test file
const vaultTestPath = path.join(__dirname, '../test/rwa/vault_nft_phase2.spec.js');
let content = fs.readFileSync(vaultTestPath, 'utf8');

// Replace the entire beginning up to the return statement
const oldPattern = /const \{ expect \} = require\("chai"\);[\s\S]*?return \{ vaultNFT, compliance, owner, user1, user2, notary, admin \};/;

const newFixture = `const { expect } = require("chai");
const { ethers } = require("hardhat");
const { loadFixture } = require("@nomicfoundation/hardhat-network-helpers");
const { deployPhase2Fixture } = require("../fixtures/phase2Fixture");

/**
 * Phase 2 VaultProofNFT Tests
 * Tests using unified Phase 2 fixture
 */
describe("VaultProofNFT (Phase 2 - Upgradeable)", function () {
  // Wrapper function for vault-specific tests
  async function deployVaultFixture() {
    const fixture = await deployPhase2Fixture();
    
    // Get notary signer
    const signers = await ethers.getSigners();
    const notary = signers[6]; // 7th signer
    
    // Grant NOTARY_ROLE for vault minting
    await fixture.vaultNFT.grantRole(
      await fixture.vaultNFT.NOTARY_ROLE(),
      notary.address
    );
    
    // Setup user compliance (needed for vault operations)
    await fixture.compliance.connect(fixture.admin).updateProfile(
      fixture.user1.address,
      "0x5553", // US
      ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")),
      true // accredited
    );
    
    return {
      vaultNFT: fixture.vaultNFT,
      compliance: fixture.compliance,
      owner: fixture.owner,
      user1: fixture.user1,
      user2: fixture.user2,
      admin: fixture.admin,
      notary,
    };
  }

  // Replace: return { vaultNFT, compliance, owner, user1, user2, notary, admin };`;

// Replace old fixture with new
content = content.replace(oldPattern, newFixture);

// Write back
fs.writeFileSync(vaultTestPath, content, 'utf8');

console.log('✅ Fixed vault_nft_phase2.spec.js with unified fixture!');
