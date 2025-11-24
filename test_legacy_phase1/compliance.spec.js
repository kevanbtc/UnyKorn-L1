const { expect } = require("chai");
const { ethers } = require("hardhat");
const { loadFixture, time } = require("@nomicfoundation/hardhat-network-helpers");

describe("ComplianceRegistry", function () {
  async function deployFixture() {
    const [owner, admin, user1, user2, user3] = await ethers.getSigners();

    const ComplianceRegistry = await ethers.getContractFactory("ComplianceRegistry");
    const compliance = await ComplianceRegistry.deploy(admin.address);
    
    // Grant COMPLIANCE_ROLE to admin
    const COMPLIANCE_ROLE = ethers.keccak256(ethers.toUtf8Bytes("COMPLIANCE_ROLE"));
    await compliance.connect(admin).grantRole(COMPLIANCE_ROLE, admin.address);

    return { compliance, owner, admin, user1, user2, user3 };
  }

  describe("Deployment", function () {
    it("Should set the correct admin", async function () {
      const { compliance, admin } = await loadFixture(deployFixture);
      const ADMIN_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ADMIN_ROLE"));
      expect(await compliance.hasRole(ADMIN_ROLE, admin.address)).to.be.true;
    });

    it("Should have default jurisdiction rules", async function () {
      const { compliance } = await loadFixture(deployFixture);
      const usRule = await compliance.jurisdictionRules("US");
      expect(usRule.requiresKYC).to.be.true;
      expect(usRule.requiresAccreditation).to.be.true;
    });
  });

  describe("KYC Profile Management", function () {
    it("Should create KYC profile", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60; // 1 year
      await compliance.connect(admin).updateProfile(
        user1.address,
        true, // hasKYC
        true, // accreditedInvestor
        expiry,
        "US"
      );

      const profile = await compliance.profiles(user1.address);
      expect(profile.hasKYC).to.be.true;
      expect(profile.accreditedInvestor).to.be.true;
      expect(profile.jurisdiction).to.equal("US");
    });

    it("Should detect expired KYC", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 30 * 24 * 60 * 60; // 30 days
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), false);

      // Fast forward past expiry
      await time.increase(31 * 24 * 60 * 60);

      const profile = await compliance.profiles(user1.address);
      expect(profile.hasKYC).to.be.true; // Still marked true in storage
      
      // But compliance check should fail
      await expect(compliance.canTransfer(user1.address, user1.address, 1000)).to.be.reverted;
    });

    it("Should update existing profile", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployFixture);

      const expiry1 = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), false);

      const expiry2 = (await time.latest()) + 730 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x4742", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);

      const profile = await compliance.profiles(user1.address);
      expect(profile.accreditedInvestor).to.be.true;
      expect(profile.jurisdiction).to.equal("GB");
    });

    it("Should batch update profiles", async function () {
      const { compliance, admin, user1, user2, user3 } = await loadFixture(deployFixture);

      const addresses = [user1.address, user2.address, user3.address];
      const hasKYC = [true, true, true];
      const accredited = [true, false, true];
      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      const expiries = [expiry, expiry, expiry];
      const jurisdictions = ["US", "GB", "SG"];

      await compliance.connect(admin).batchUpdateProfiles(
        addresses,
        hasKYC,
        accredited,
        expiries,
        jurisdictions
      );

      const profile1 = await compliance.profiles(user1.address);
      expect(profile1.hasKYC).to.be.true;
      expect(profile1.accreditedInvestor).to.be.true;

      const profile2 = await compliance.profiles(user2.address);
      expect(profile2.accreditedInvestor).to.be.false;
    });
  });

  describe("Sanctions Management", function () {
    it("Should add address to sanctions list", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployFixture);

      await compliance.connect(admin).sanctionAddress(user1.address);

      const profile = await compliance.profiles(user1.address);
      expect(profile.status).to.equal(2); // Sanctioned
    });

    it("Should remove address from sanctions list", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployFixture);

      await compliance.connect(admin).sanctionAddress(user1.address);
      await compliance.connect(admin).unsanctionAddress(user1.address);

      const profile = await compliance.profiles(user1.address);
      expect(profile.status).to.equal(0); // Clear
    });

    it("Should block transfers from sanctioned address", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      await compliance.connect(admin).updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      await compliance.connect(admin).sanctionAddress(user1.address);

      await expect(
        compliance.canTransfer(user1.address, user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });
  });

  describe("Wallet Freeze", function () {
    it("Should freeze wallet", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployFixture);

      await compliance.connect(admin).freezeWallet(user1.address);

      const profile = await compliance.profiles(user1.address);
      expect(profile.status).to.equal(1); // Frozen
    });

    it("Should unfreeze wallet", async function () {
      const { compliance, admin, user1 } = await loadFixture(deployFixture);

      await compliance.connect(admin).freezeWallet(user1.address);
      await compliance.connect(admin).unfreezeWallet(user1.address);

      const profile = await compliance.profiles(user1.address);
      expect(profile.status).to.equal(0); // Clear
    });

    it("Should block transfers from frozen wallet", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      await compliance.connect(admin).updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      await compliance.connect(admin).freezeWallet(user1.address);

      await expect(
        compliance.canTransfer(user1.address, user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });
  });

  describe("Jurisdiction Rules", function () {
    it("Should configure jurisdiction rules", async function () {
      const { compliance, admin } = await loadFixture(deployFixture);

      await compliance.connect(admin).configureJurisdiction(
        "AE", // United Arab Emirates
        true, // requiresKYC
        false, // requiresAccreditation
        ethers.parseEther("5000000"), // $5M max transfer
        ethers.parseEther("1000000") // $1M daily limit
      );

      const rule = await compliance.jurisdictionRules("AE");
      expect(rule.requiresKYC).to.be.true;
      expect(rule.requiresAccreditation).to.be.false;
      expect(rule.maxTransfer).to.equal(ethers.parseEther("5000000"));
    });

    it("Should enforce accreditation requirements", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      
      // User1 is accredited
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      
      // User2 is not accredited but US requires it
      await compliance.connect(admin).updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), false);

      // User2 cannot receive transfers in US jurisdiction
      await expect(
        compliance.canTransfer(user1.address, user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });

    it("Should enforce max transfer limits", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      await compliance.connect(admin).updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      // US maxTransfer is $10M by default
      const overLimit = ethers.parseEther("11000000"); // $11M

      await expect(
        compliance.canTransfer(user1.address, user2.address, overLimit)
      ).to.be.reverted;
    });
  });

  describe("Cross-Border Restrictions", function () {
    it("Should allow same-jurisdiction transfers", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x4742", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      await compliance.connect(admin).updateProfile(user1.address, "0x4742", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);

      await expect(
        compliance.canTransfer(user1.address, user2.address, ethers.parseEther("1000"))
      ).to.not.be.reverted;
    });

    it("Should restrict cross-border transfers", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      await compliance.connect(admin).updateProfile(user2.address, "0x434E", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      // Block US -> CN transfers
      await compliance.connect(admin).restrictCrossBorder("US", "CN");

      await expect(
        compliance.canTransfer(user1.address, user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });

    it("Should allow cross-border transfers after restriction removal", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      await compliance.connect(admin).updateProfile(user2.address, "0x5347", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      await compliance.connect(admin).restrictCrossBorder("US", "SG");
      await compliance.connect(admin).allowCrossBorder("US", "SG");

      await expect(
        compliance.canTransfer(user1.address, user2.address, ethers.parseEther("1000"))
      ).to.not.be.reverted;
    });
  });

  describe("Travel Rule Metadata", function () {
    it("Should require metadata for large transfers", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      await compliance.connect(admin).updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      const largeAmount = ethers.parseEther("2000"); // > $1000 threshold
      const metadataCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmTravelRule123"));

      await expect(
        compliance.connect(admin).recordTravelRule(
          user1.address,
          user2.address,
          largeAmount,
          metadataCID
        )
      ).to.emit(compliance, "TravelRuleRecorded");
    });
  });

  describe("Daily Transfer Limits", function () {
    it("Should track daily transfer amounts", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      await compliance.connect(admin).updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      const amount1 = ethers.parseEther("500000");
      const amount2 = ethers.parseEther("600000");

      // First transfer should pass
      await compliance.canTransfer(user1.address, user2.address, amount1);

      // Second transfer exceeds daily limit ($1M for US)
      await expect(
        compliance.canTransfer(user1.address, user2.address, amount2)
      ).to.be.reverted;
    });

    it("Should reset daily limits after 24 hours", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      await compliance.connect(admin).updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      const amount = ethers.parseEther("900000");

      await compliance.canTransfer(user1.address, user2.address, amount);

      // Fast forward 25 hours
      await time.increase(25 * 60 * 60);

      // Should allow transfer again
      await expect(
        compliance.canTransfer(user1.address, user2.address, amount)
      ).to.not.be.reverted;
    });
  });

  describe("Global Circuit Breaker", function () {
    it("Should enable global circuit breaker", async function () {
      const { compliance, admin } = await loadFixture(deployFixture);

      await compliance.connect(admin).setGlobalCircuitBreaker(true);
      expect(await compliance.globalCircuitBreaker()).to.be.true;
    });

    it("Should block all transfers when circuit breaker is active", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      await compliance.connect(admin).updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      await compliance.connect(admin).setGlobalCircuitBreaker(true);

      await expect(
        compliance.canTransfer(user1.address, user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });

    it("Should resume transfers after circuit breaker is disabled", async function () {
      const { compliance, admin, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(admin).updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
      await compliance.connect(admin).updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      await compliance.connect(admin).setGlobalCircuitBreaker(true);
      await compliance.connect(admin).setGlobalCircuitBreaker(false);

      await expect(
        compliance.canTransfer(user1.address, user2.address, ethers.parseEther("1000"))
      ).to.not.be.reverted;
    });
  });

  describe("Access Control", function () {
    it("Should prevent non-admin from updating profiles", async function () {
      const { compliance, user1, user2 } = await loadFixture(deployFixture);

      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await expect(
        compliance.connect(user1).updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true)
      ).to.be.reverted;
    });

    it("Should prevent non-admin from sanctioning addresses", async function () {
      const { compliance, user1, user2 } = await loadFixture(deployFixture);

      await expect(
        compliance.connect(user1).sanctionAddress(user2.address)
      ).to.be.reverted;
    });

    it("Should prevent non-admin from configuring jurisdictions", async function () {
      const { compliance, user1 } = await loadFixture(deployFixture);

      await expect(
        compliance.connect(user1).configureJurisdiction("XX", true, false, 0, 0)
      ).to.be.reverted;
    });
  });
});


