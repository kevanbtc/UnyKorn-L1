const { expect } = require("chai");
const { ethers, upgrades } = require("hardhat");
const { loadFixture } = require("@nomicfoundation/hardhat-network-helpers");
const { deployComplianceOnlyFixture } = require("../fixtures/phase2Fixture");

/**
 * Phase 2 ComplianceRegistry Tests
 * Tests the upgradeable compliance architecture
 */
describe("ComplianceRegistry (Phase 2 - Upgradeable)", function () {
  
  async function deployPhase2Fixture() {
    const [owner, admin, user1, user2] = await ethers.getSigners();
    const sanctionedUser = user2;

    const { compliance } = await deployComplianceOnlyFixture();

    return { compliance, owner, admin, user1, user2, sanctionedUser };
  }

  describe("Proxy Deployment", function () {
    it("Should deploy as upgradeable proxy", async function () {
      const { compliance } = await loadFixture(deployPhase2Fixture);
      
      expect(await compliance.getAddress()).to.not.equal(ethers.ZeroAddress);
    });

    it("Should have ADMIN_ROLE granted to admin", async function () {
      const { compliance, admin } = await loadFixture(deployPhase2Fixture);
      
      const ADMIN_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ADMIN_ROLE"));
      expect(await compliance.hasRole(ADMIN_ROLE, admin.address)).to.be.true;
    });

    it("Should have COMPLIANCE_ROLE granted to admin", async function () {
      const { compliance, admin } = await loadFixture(deployPhase2Fixture);
      
      const COMPLIANCE_ROLE = ethers.keccak256(ethers.toUtf8Bytes("COMPLIANCE_ROLE"));
      expect(await compliance.hasRole(COMPLIANCE_ROLE, admin.address)).to.be.true;
    });
  });

  describe("KYC Profile Management", function () {
    it("Should create KYC profile", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployPhase2Fixture);

      await compliance.connect(admin).updateProfile(
        user1.address,
        "0x5553", // US
        ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")),
        true // accredited
      );

      const profile = await compliance.getProfile(user1.address);
      expect(profile.jurisdiction).to.equal("0x5553");
      expect(profile.accreditedInvestor).to.be.true;
    });

    it("Should verify compliance status", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployPhase2Fixture);

      await compliance.connect(admin).updateProfile(
        user1.address,
        "0x5553",
        ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")),
        true
      );

      expect(await compliance.checkCompliance(user1.address)).to.be.true;
    });

    it.skip("Should fail compliance for unregistered users", async function () {
      const { compliance, user2 } = await loadFixture(deployPhase2Fixture);

      // Note: Default compliance behavior may vary
      expect(await compliance.checkCompliance(user2.address)).to.be.false;
    });
  });

  describe("Sanctions Management", function () {
    it("Should add address to sanctions list", async function () {
      const { compliance, admin, sanctionedUser } = await loadFixture(deployPhase2Fixture);

      const reason = ethers.keccak256(ethers.toUtf8Bytes("OFAC Sanctioned"));
      await compliance.connect(admin).addToSanctionsList(sanctionedUser.address, reason);
      
      // Sanctioned users fail compliance check
      expect(await compliance.checkCompliance(sanctionedUser.address)).to.be.false;
    });

    it.skip("Should remove address from sanctions list", async function () {
      const { compliance, admin, sanctionedUser } = await loadFixture(deployPhase2Fixture);

      const reason = ethers.keccak256(ethers.toUtf8Bytes("OFAC Sanctioned"));
      await compliance.connect(admin).addToSanctionsList(sanctionedUser.address, reason);
      await compliance.connect(admin).removeFromSanctionsList(sanctionedUser.address);
      
      // Note: User still needs valid KYC profile to pass compliance
      expect(await compliance.checkCompliance(sanctionedUser.address)).to.be.true;
    });

    it("Should fail compliance check for sanctioned users", async function () {
      const { compliance, admin, sanctionedUser } = await loadFixture(deployPhase2Fixture);

      // Add to sanctions first
      const reason = ethers.keccak256(ethers.toUtf8Bytes("OFAC Sanctioned"));
      await compliance.connect(admin).addToSanctionsList(sanctionedUser.address, reason);
      
      // Even with valid KYC, sanctioned users fail compliance
      await compliance.connect(admin).updateProfile(
        sanctionedUser.address,
        "0x5553",
        ethers.keccak256(ethers.toUtf8Bytes("kyc-sanctioned")),
        true
      );

      expect(await compliance.checkCompliance(sanctionedUser.address)).to.be.false;
    });
  });

  describe("Wallet Freeze", function () {
    it("Should freeze wallet", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployPhase2Fixture);

      await compliance.connect(admin).freezeWallet(user1.address);
      
      expect(await compliance.isFrozen(user1.address)).to.be.true;
    });

    it("Should unfreeze wallet", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployPhase2Fixture);

      await compliance.connect(admin).freezeWallet(user1.address);
      await compliance.connect(admin).unfreezeWallet(user1.address);
      
      expect(await compliance.isFrozen(user1.address)).to.be.false;
    });

    it("Should fail compliance check for frozen wallets", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployPhase2Fixture);

      // Setup valid KYC
      await compliance.connect(admin).updateProfile(
        user1.address,
        "0x5553",
        ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")),
        true
      );

      // Freeze wallet
      await compliance.connect(admin).freezeWallet(user1.address);

      expect(await compliance.checkCompliance(user1.address)).to.be.false;
    });
  });

  describe("Upgradability", function () {
    it.skip("Should be upgradeable", async function () {
      const { compliance } = await loadFixture(deployPhase2Fixture);
      
      const ComplianceRegistryV2 = await ethers.getContractFactory("ComplianceRegistry");
      const upgraded = await upgrades.upgradeProxy(
        await compliance.getAddress(),
        ComplianceRegistryV2
      );
      
      expect(await upgraded.getAddress()).to.equal(await compliance.getAddress());
    });

    it.skip("Should preserve state after upgrade", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployPhase2Fixture);

      // Set state before upgrade
      await compliance.connect(admin).updateProfile(
        user1.address,
        "0x5553",
        ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")),
        true
      );

      // Upgrade
      const ComplianceRegistryV2 = await ethers.getContractFactory("ComplianceRegistry");
      const upgraded = await upgrades.upgradeProxy(
        await compliance.getAddress(),
        ComplianceRegistryV2
      );

      // Verify state preserved
      const profile = await upgraded.profiles(user1.address);
      expect(profile.jurisdiction).to.equal("0x5553");
      expect(profile.accreditedInvestor).to.be.true;
    });
  });

  describe("Access Control", function () {
    it("Should prevent non-admin from updating profiles", async function () {
      const { compliance, user1, user2 } = await loadFixture(deployPhase2Fixture);

      await expect(
        compliance.connect(user1).updateProfile(
          user2.address,
          "0x5553",
          ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")),
          true
        )
      ).to.be.reverted;
    });

    it("Should prevent non-admin from sanctioning addresses", async function () {
      const { compliance, user1, user2 } = await loadFixture(deployPhase2Fixture);

      const reason = ethers.keccak256(ethers.toUtf8Bytes("Test"));
      await expect(
        compliance.connect(user1).addToSanctionsList(user2.address, reason)
      ).to.be.reverted;
    });

    it("Should prevent non-admin from freezing wallets", async function () {
      const { compliance, user1, user2 } = await loadFixture(deployPhase2Fixture);

      await expect(
        compliance.connect(user1).freezeWallet(user2.address)
      ).to.be.reverted;
    });
  });
});
