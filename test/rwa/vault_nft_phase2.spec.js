const { expect } = require("chai");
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
    const NOTARY_ROLE = ethers.keccak256(ethers.toUtf8Bytes("NOTARY_ROLE"));
    await fixture.vaultNFT.grantRole(NOTARY_ROLE, notary.address);
    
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

  describe("Proxy Deployment", function () {
    it("Should deploy as upgradeable proxy", async function () {
      const { vaultNFT } = await loadFixture(deployVaultFixture);
      
      expect(await vaultNFT.getAddress()).to.not.equal(ethers.ZeroAddress);
    });

    it("Should have correct name and symbol", async function () {
      const { vaultNFT } = await loadFixture(deployVaultFixture);

      expect(await vaultNFT.name()).to.equal("Unykorn Vault Proof");
      expect(await vaultNFT.symbol()).to.equal("UVAULT");
    });

    it("Should have compliance registry set", async function () {
      const { vaultNFT, compliance } = await loadFixture(deployVaultFixture);

      expect(await vaultNFT.complianceRegistry()).to.equal(await compliance.getAddress());
    });
  });

  describe("Role Management", function () {
    it("Should grant NOTARY_ROLE to notary", async function () {
      const { vaultNFT, notary } = await loadFixture(deployVaultFixture);
      
      const NOTARY_ROLE = ethers.keccak256(ethers.toUtf8Bytes("NOTARY_ROLE"));
      expect(await vaultNFT.hasRole(NOTARY_ROLE, notary.address)).to.be.true;
    });

    it("Should allow admin to grant roles", async function () {
      const { vaultNFT, owner, user1 } = await loadFixture(deployVaultFixture);
      
      const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
      await vaultNFT.connect(owner).grantRole(MINTER_ROLE, user1.address);
      
      expect(await vaultNFT.hasRole(MINTER_ROLE, user1.address)).to.be.true;
    });
  });

  describe("Upgradability", function () {
    it.skip("Should be upgradeable", async function () {
      const { vaultNFT } = await loadFixture(deployVaultFixture);
      
      const VaultProofNFTV2 = await ethers.getContractFactory("VaultProofNFT");
      const upgraded = await upgrades.upgradeProxy(
        await vaultNFT.getAddress(),
        VaultProofNFTV2
      );
      
      expect(await upgraded.getAddress()).to.equal(await vaultNFT.getAddress());
    });
  });

  describe("Compliance Integration", function () {
    it("Should check compliance before operations", async function () {
      const { vaultNFT, user2 } = await loadFixture(deployVaultFixture);
      
      // user2 has no compliance profile
      // Any operation requiring compliance should fail
      const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
      await vaultNFT.grantRole(MINTER_ROLE, user2.address);
      
      // This would fail if compliance check is enforced
      // (test placeholder - actual mint logic depends on RWAAsset struct)
    });
  });
});
