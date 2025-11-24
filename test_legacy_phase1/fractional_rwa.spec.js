const { expect } = require("chai");
const { ethers } = require("hardhat");
const { loadFixture, time } = require("@nomicfoundation/hardhat-network-helpers");

describe("FractionalRWA", function () {
  async function deployFixture() {
    const [owner, user1, user2, user3, user4] = await ethers.getSigners();

    // Deploy ComplianceRegistry
    const ComplianceRegistry = await ethers.getContractFactory("ComplianceRegistry");
    const compliance = await ComplianceRegistry.deploy(owner.address);
    
    // Note: COMPLIANCE_ROLE is already granted to owner by constructor

    // Deploy VaultProofNFT
    const VaultProofNFT = await ethers.getContractFactory("VaultProofNFT");
    const vaultNFT = await VaultProofNFT.deploy(
      "Unykorn Vault Receipts",
      "UVR",
      "ipfs://"
    );
    await vaultNFT.setComplianceRegistry(await compliance.getAddress());

    // Mint backing NFT
    const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
    await compliance.updateProfile(owner.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-owner")), true);
    
    const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
    await vaultNFT.mintVaultProof(owner.address, proofCID, ethers.parseEther("1000000"), "US");
    const assetId = 0;

    // Deploy FractionalRWA
    const FractionalRWA = await ethers.getContractFactory("FractionalRWA");
    const fractional = await FractionalRWA.deploy(
      "Unykorn Property Shares",
      "URWA-P1",
      owner.address,
      await vaultNFT.getAddress(),
      assetId,
      ethers.parseEther("1000000"), // 1M shares
      true // requiresAccreditation
    );

    // Setup user compliance
    await compliance.updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
    await compliance.updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);
    await compliance.updateProfile(user3.address, "0x4742", ethers.keccak256(ethers.toUtf8Bytes("kyc-user3")), false); // Not accredited
    await compliance.updateProfile(user4.address, "0x5347", ethers.keccak256(ethers.toUtf8Bytes("kyc-user4")), true);

    return { fractional, vaultNFT, compliance, owner, user1, user2, user3, user4, assetId };
  }

  describe("Deployment", function () {
    it("Should set correct name and symbol", async function () {
      const { fractional } = await loadFixture(deployFixture);

      expect(await fractional.name()).to.equal("Unykorn Property Shares");
      expect(await fractional.symbol()).to.equal("URWA-P1");
    });

    it("Should link to backing NFT", async function () {
      const { fractional, vaultNFT, assetId } = await loadFixture(deployFixture);

      expect(await fractional.backingNFT()).to.equal(await vaultNFT.getAddress());
      expect(await fractional.backingAssetId()).to.equal(assetId);
    });

    it("Should set total shares correctly", async function () {
      const { fractional } = await loadFixture(deployFixture);

      expect(await fractional.totalShares()).to.equal(ethers.parseEther("1000000"));
    });

    it("Should require accreditation if configured", async function () {
      const { fractional } = await loadFixture(deployFixture);

      expect(await fractional.requiresAccreditation()).to.be.true;
    });
  });

  describe("Share Class Management", function () {
    it("Should mint COMMON shares", async function () {
      const { fractional, owner, user1 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      const shares = ethers.parseEther("10000");

      await expect(fractional.connect(owner).issueByPartition(COMMON, user1.address, shares, "0x"))
        .to.emit(fractional, "IssuedByPartition")
        .withArgs(COMMON, user1.address, shares, "0x");

      expect(await fractional.balanceOfByPartition(COMMON, user1.address)).to.equal(shares);
    });

    it("Should mint PREFERRED shares", async function () {
      const { fractional, owner, user1 } = await loadFixture(deployFixture);

      const PREFERRED = ethers.keccak256(ethers.toUtf8Bytes("PREFERRED"));
      const shares = ethers.parseEther("5000");

      await fractional.connect(owner).issueByPartition(PREFERRED, user1.address, shares, "0x");

      expect(await fractional.balanceOfByPartition(PREFERRED, user1.address)).to.equal(shares);
    });

    it("Should mint RESTRICTED shares", async function () {
      const { fractional, owner, user1 } = await loadFixture(deployFixture);

      const RESTRICTED = ethers.keccak256(ethers.toUtf8Bytes("RESTRICTED"));
      const shares = ethers.parseEther("15000");

      await fractional.connect(owner).issueByPartition(RESTRICTED, user1.address, shares, "0x");

      expect(await fractional.balanceOfByPartition(RESTRICTED, user1.address)).to.equal(shares);
    });

    it("Should not exceed total shares", async function () {
      const { fractional, owner, user1 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      const tooManyShares = ethers.parseEther("1500000"); // Exceeds 1M total

      await expect(
        fractional.connect(owner).issueByPartition(COMMON, user1.address, tooManyShares, "0x")
      ).to.be.reverted;
    });
  });

  describe("Transfer Restrictions", function () {
    it("Should allow transfers between accredited investors", async function () {
      const { fractional, owner, user1, user2 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      const shares = ethers.parseEther("10000");

      await fractional.connect(owner).issueByPartition(COMMON, user1.address, shares, "0x");

      await expect(
        fractional.connect(user1).transferByPartition(COMMON, user2.address, ethers.parseEther("2000"), "0x")
      ).to.emit(fractional, "TransferByPartition");

      expect(await fractional.balanceOfByPartition(COMMON, user2.address)).to.equal(ethers.parseEther("2000"));
    });

    it("Should block transfers to non-accredited investors", async function () {
      const { fractional, owner, user1, user3 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      const shares = ethers.parseEther("10000");

      await fractional.connect(owner).issueByPartition(COMMON, user1.address, shares, "0x");

      // user3 is not accredited
      await expect(
        fractional.connect(user1).transferByPartition(COMMON, user3.address, ethers.parseEther("2000"), "0x")
      ).to.be.reverted;
    });

    it("Should enforce jurisdiction restrictions", async function () {
      const { fractional, compliance, owner, user1, user4 } = await loadFixture(deployFixture);

      // Restrict US -> SG transfers
      await compliance.connect(owner).restrictCrossBorder("US", "SG");

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      const shares = ethers.parseEther("10000");

      await fractional.connect(owner).issueByPartition(COMMON, user1.address, shares, "0x");

      await expect(
        fractional.connect(user1).transferByPartition(COMMON, user4.address, ethers.parseEther("2000"), "0x")
      ).to.be.reverted;
    });
  });

  describe("Lock-Up Periods (Rule 144)", function () {
    it("Should enforce 180-day lock-up for RESTRICTED shares", async function () {
      const { fractional, owner, user1, user2 } = await loadFixture(deployFixture);

      const RESTRICTED = ethers.keccak256(ethers.toUtf8Bytes("RESTRICTED"));
      const shares = ethers.parseEther("10000");

      await fractional.connect(owner).issueByPartition(RESTRICTED, user1.address, shares, "0x");

      // Try to transfer immediately (should fail)
      await expect(
        fractional.connect(user1).transferByPartition(RESTRICTED, user2.address, shares, "0x")
      ).to.be.reverted;
    });

    it("Should allow RESTRICTED transfers after 180 days", async function () {
      const { fractional, owner, user1, user2 } = await loadFixture(deployFixture);

      const RESTRICTED = ethers.keccak256(ethers.toUtf8Bytes("RESTRICTED"));
      const shares = ethers.parseEther("10000");

      await fractional.connect(owner).issueByPartition(RESTRICTED, user1.address, shares, "0x");

      // Fast forward 181 days
      await time.increase(181 * 24 * 60 * 60);

      await expect(
        fractional.connect(user1).transferByPartition(RESTRICTED, user2.address, shares, "0x")
      ).to.emit(fractional, "TransferByPartition");
    });

    it("Should not lock COMMON shares", async function () {
      const { fractional, owner, user1, user2 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      const shares = ethers.parseEther("10000");

      await fractional.connect(owner).issueByPartition(COMMON, user1.address, shares, "0x");

      // Should transfer immediately
      await expect(
        fractional.connect(user1).transferByPartition(COMMON, user2.address, shares, "0x")
      ).to.emit(fractional, "TransferByPartition");
    });
  });

  describe("Investor Cap (Rule 2000)", function () {
    it("Should enforce maximum investor count", async function () {
      const { fractional, owner } = await loadFixture(deployFixture);

      // Set low investor cap for testing
      await fractional.connect(owner).setMaxInvestors(5);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));

      // Issue to 5 investors
      const signers = await ethers.getSigners();
      for (let i = 5; i < 10; i++) {
        const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
        const compliance = await ethers.getContractAt(
          "ComplianceRegistry",
          await fractional.complianceRegistry()
        );
        await compliance.connect(owner).updateProfile(signers[i].address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes(`kyc-signer${i}`)), true);
        
        await fractional.connect(owner).issueByPartition(COMMON, signers[i].address, ethers.parseEther("1000"), "0x");
      }

      // 6th investor should fail
      const newInvestor = signers[10];
      const compliance = await ethers.getContractAt(
        "ComplianceRegistry",
        await fractional.complianceRegistry()
      );
      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(owner).updateProfile(newInvestor.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-newInvestor")), true);

      await expect(
        fractional.connect(owner).issueByPartition(COMMON, newInvestor.address, ethers.parseEther("1000"), "0x")
      ).to.be.reverted;
    });

    it("Should not count investors who divest completely", async function () {
      const { fractional, owner, user1, user2 } = await loadFixture(deployFixture);

      await fractional.connect(owner).setMaxInvestors(2);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));

      // Issue to user1
      await fractional.connect(owner).issueByPartition(COMMON, user1.address, ethers.parseEther("10000"), "0x");

      // Issue to user2
      await fractional.connect(owner).issueByPartition(COMMON, user2.address, ethers.parseEther("10000"), "0x");

      // user1 redeems all shares
      await fractional.connect(user1).redeemByPartition(COMMON, ethers.parseEther("10000"), "0x");

      // Should allow new investor now
      const user3 = (await ethers.getSigners())[5];
      const compliance = await ethers.getContractAt(
        "ComplianceRegistry",
        await fractional.complianceRegistry()
      );
      const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
      await compliance.connect(owner).updateProfile(user3.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user3")), true);

      await expect(
        fractional.connect(owner).issueByPartition(COMMON, user3.address, ethers.parseEther("5000"), "0x")
      ).to.not.be.reverted;
    });
  });

  describe("Partition Conversions", function () {
    it("Should convert PREFERRED to COMMON", async function () {
      const { fractional, owner, user1 } = await loadFixture(deployFixture);

      const PREFERRED = ethers.keccak256(ethers.toUtf8Bytes("PREFERRED"));
      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      const shares = ethers.parseEther("10000");

      await fractional.connect(owner).issueByPartition(PREFERRED, user1.address, shares, "0x");

      await expect(
        fractional.connect(user1).convertPartition(PREFERRED, COMMON, shares)
      ).to.emit(fractional, "PartitionConverted");

      expect(await fractional.balanceOfByPartition(PREFERRED, user1.address)).to.equal(0);
      expect(await fractional.balanceOfByPartition(COMMON, user1.address)).to.equal(shares);
    });

    it("Should not convert COMMON to PREFERRED", async function () {
      const { fractional, owner, user1 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      const PREFERRED = ethers.keccak256(ethers.toUtf8Bytes("PREFERRED"));
      const shares = ethers.parseEther("10000");

      await fractional.connect(owner).issueByPartition(COMMON, user1.address, shares, "0x");

      await expect(
        fractional.connect(user1).convertPartition(COMMON, PREFERRED, shares)
      ).to.be.reverted;
    });

    it("Should not convert RESTRICTED before lock-up", async function () {
      const { fractional, owner, user1 } = await loadFixture(deployFixture);

      const RESTRICTED = ethers.keccak256(ethers.toUtf8Bytes("RESTRICTED"));
      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      const shares = ethers.parseEther("10000");

      await fractional.connect(owner).issueByPartition(RESTRICTED, user1.address, shares, "0x");

      await expect(
        fractional.connect(user1).convertPartition(RESTRICTED, COMMON, shares)
      ).to.be.reverted;
    });
  });

  describe("Redemption Mechanics", function () {
    it("Should redeem shares", async function () {
      const { fractional, owner, user1 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      const shares = ethers.parseEther("10000");

      await fractional.connect(owner).issueByPartition(COMMON, user1.address, shares, "0x");

      const redeemAmount = ethers.parseEther("3000");
      await expect(fractional.connect(user1).redeemByPartition(COMMON, redeemAmount, "0x"))
        .to.emit(fractional, "RedeemedByPartition");

      expect(await fractional.balanceOfByPartition(COMMON, user1.address)).to.equal(ethers.parseEther("7000"));
    });

    it("Should allow forced redemption by admin", async function () {
      const { fractional, owner, user1 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      const shares = ethers.parseEther("10000");

      await fractional.connect(owner).issueByPartition(COMMON, user1.address, shares, "0x");

      await expect(
        fractional.connect(owner).operatorRedeemByPartition(COMMON, user1.address, shares, "0x", "0x")
      ).to.emit(fractional, "RedeemedByPartition");

      expect(await fractional.balanceOfByPartition(COMMON, user1.address)).to.equal(0);
    });
  });

  describe("NAV Tracking", function () {
    it("Should update NAV per share", async function () {
      const { fractional, owner } = await loadFixture(deployFixture);

      const newNAV = ethers.parseEther("1.05"); // $1.05 per share
      await expect(fractional.connect(owner).updateNAV(newNAV))
        .to.emit(fractional, "NAVUpdated")
        .withArgs(newNAV, await time.latest());

      expect(await fractional.navPerShare()).to.equal(newNAV);
    });

    it("Should detect stale NAV", async function () {
      const { fractional, owner } = await loadFixture(deployFixture);

      await fractional.connect(owner).updateNAV(ethers.parseEther("1.00"));

      // Fast forward 25 hours
      await time.increase(25 * 60 * 60);

      expect(await fractional.isNAVStale()).to.be.true;
    });

    it("Should not allow operations with stale NAV", async function () {
      const { fractional, owner, user1 } = await loadFixture(deployFixture);

      await fractional.connect(owner).updateNAV(ethers.parseEther("1.00"));

      // Fast forward past staleness threshold
      await time.increase(25 * 60 * 60);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));

      await expect(
        fractional.connect(owner).issueByPartition(COMMON, user1.address, ethers.parseEther("1000"), "0x")
      ).to.be.reverted;
    });
  });

  describe("ERC20 Interface Disabled", function () {
    it("Should block standard ERC20 transfer", async function () {
      const { fractional, owner, user1, user2 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      await fractional.connect(owner).issueByPartition(COMMON, user1.address, ethers.parseEther("10000"), "0x");

      await expect(
        fractional.connect(user1).transfer(user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });

    it("Should block standard ERC20 approve", async function () {
      const { fractional, owner, user1, user2 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      await fractional.connect(owner).issueByPartition(COMMON, user1.address, ethers.parseEther("10000"), "0x");

      await expect(
        fractional.connect(user1).approve(user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });

    it("Should block standard ERC20 transferFrom", async function () {
      const { fractional, owner, user1, user2 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      await fractional.connect(owner).issueByPartition(COMMON, user1.address, ethers.parseEther("10000"), "0x");

      await expect(
        fractional.connect(user2).transferFrom(user1.address, user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });
  });

  describe("Access Control", function () {
    it("Should prevent non-admin from issuing shares", async function () {
      const { fractional, user1, user2 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));

      await expect(
        fractional.connect(user1).issueByPartition(COMMON, user2.address, ethers.parseEther("1000"), "0x")
      ).to.be.reverted;
    });

    it("Should prevent non-admin from updating NAV", async function () {
      const { fractional, user1 } = await loadFixture(deployFixture);

      await expect(
        fractional.connect(user1).updateNAV(ethers.parseEther("1.10"))
      ).to.be.reverted;
    });

    it("Should allow admin to pause", async function () {
      const { fractional, owner } = await loadFixture(deployFixture);

      await fractional.connect(owner).pause();
      expect(await fractional.paused()).to.be.true;
    });

    it("Should prevent operations when paused", async function () {
      const { fractional, owner, user1, user2 } = await loadFixture(deployFixture);

      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      await fractional.connect(owner).issueByPartition(COMMON, user1.address, ethers.parseEther("10000"), "0x");

      await fractional.connect(owner).pause();

      await expect(
        fractional.connect(user1).transferByPartition(COMMON, user2.address, ethers.parseEther("1000"), "0x")
      ).to.be.reverted;
    });
  });
});


