const { expect } = require("chai");
const { ethers } = require("hardhat");
const { loadFixture } = require("@nomicfoundation/hardhat-network-helpers");

describe("VaultProofNFT", function () {
  async function deployFixture() {
    const [owner, user1, user2, notary] = await ethers.getSigners();

    // Deploy ComplianceRegistry
    const ComplianceRegistry = await ethers.getContractFactory("ComplianceRegistry");
    const complianceRegistry = await ComplianceRegistry.deploy(owner.address);

    // Deploy VaultProofNFT
    const VaultProofNFT = await ethers.getContractFactory("VaultProofNFT");
    const vaultNFT = await VaultProofNFT.deploy(
      "Unykorn Vault Receipts",
      "UVR",
      "ipfs://"
    );
    
    // Set compliance registry
    await vaultNFT.setComplianceRegistry(await complianceRegistry.getAddress());
    
    // Note: COMPLIANCE_ROLE is already granted to owner by constructor

    // Setup compliance for users
    await complianceRegistry.updateProfile(
      user1.address,
      "0x5553", // US jurisdiction (hex bytes2)
      ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), // kycDigest
      true // accreditedInvestor
    );

    return { vaultNFT, complianceRegistry, owner, user1, user2, notary };
  }

  describe("Deployment", function () {
    it("Should set the correct admin", async function () {
      const { vaultNFT, owner } = await loadFixture(deployFixture);
      const ADMIN_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ADMIN_ROLE"));
      expect(await vaultNFT.hasRole(ADMIN_ROLE, owner.address)).to.be.true;
    });

    it("Should set ComplianceRegistry address", async function () {
      const { vaultNFT, complianceRegistry } = await loadFixture(deployFixture);
      expect(await vaultNFT.complianceRegistry()).to.equal(await complianceRegistry.getAddress());
    });
  });

  describe("Asset Minting", function () {
    it("Should mint asset with valid proof", async function () {
      const { vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof123"));
      const valuationUSD = ethers.parseEther("100000"); // $100k
      const jurisdiction = "US";

      await expect(vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, jurisdiction))
        .to.emit(vaultNFT, "Transfer")
        .withArgs(ethers.ZeroAddress, user1.address, 0);

      expect(await vaultNFT.balanceOf(user1.address)).to.equal(1);
    });

    it("Should fail if user is not compliant", async function () {
      const { vaultNFT, user2 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("50000");

      await expect(
        vaultNFT.mintVaultProof(user2.address, proofCID, valuationUSD, "US")
      ).to.be.reverted;
    });

    it("Should store asset metadata correctly", async function () {
      const { vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("75000");

      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      const asset = await vaultNFT.getAsset(0);
      expect(asset.owner).to.equal(user1.address);
      expect(asset.valuationUSD).to.equal(valuationUSD);
      expect(asset.jurisdiction).to.equal("US");
    });
  });

  describe("Asset Locking", function () {
    it("Should lock asset", async function () {
      const { vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await vaultNFT.lockAsset(0);

      const asset = await vaultNFT.getAsset(0);
      expect(asset.state).to.equal(2); // Locked state
    });

    it("Should prevent transfer of locked asset", async function () {
      const { vaultNFT, user1, user2, complianceRegistry } = await loadFixture(deployFixture);

      // Setup user2 compliance
      await complianceRegistry.updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");
      await vaultNFT.lockAsset(0);

      await expect(
        vaultNFT.connect(user1).transferFrom(user1.address, user2.address, 0)
      ).to.be.reverted;
    });

    it("Should unlock asset", async function () {
      const { vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await vaultNFT.lockAsset(0);
      await vaultNFT.unlockAsset(0);

      const asset = await vaultNFT.getAsset(0);
      expect(asset.state).to.equal(3); // Active state
    });
  });

  describe("Proof Verification", function () {
    it("Should allow proof updates by notary", async function () {
      const { vaultNFT, user1, notary, owner } = await loadFixture(deployFixture);

      // Grant notary role
      const NOTARY_ROLE = ethers.keccak256(ethers.toUtf8Bytes("NOTARY_ROLE"));
      await vaultNFT.grantRole(NOTARY_ROLE, notary.address);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof1"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      const newProofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof2"));
      await vaultNFT.connect(notary).updateProof(0, newProofCID);

      const asset = await vaultNFT.getAsset(0);
      expect(asset.proofDigest).to.equal(newProofCID);
    });

    it("Should detect expired proofs", async function () {
      const { vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      // Fast forward time beyond expiry
      await ethers.provider.send("evm_increaseTime", [181 * 24 * 60 * 60]); // 181 days
      await ethers.provider.send("evm_mine");

      const isExpired = await vaultNFT.isProofExpired(0);
      expect(isExpired).to.be.true;
    });
  });

  describe("Valuation Updates", function () {
    it("Should update asset valuation", async function () {
      const { vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      const newValuation = ethers.parseEther("120000");
      await vaultNFT.updateValuation(0, newValuation);

      const asset = await vaultNFT.getAsset(0);
      expect(asset.valuationUSD).to.equal(newValuation);
    });

    it("Should fail valuation update with zero value", async function () {
      const { vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await expect(vaultNFT.updateValuation(0, 0)).to.be.reverted;
    });
  });

  describe("Transfer Restrictions", function () {
    it("Should allow transfer between compliant users", async function () {
      const { vaultNFT, user1, user2, complianceRegistry } = await loadFixture(deployFixture);

      // Setup user2 compliance
      await complianceRegistry.updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await vaultNFT.connect(user1).transferFrom(user1.address, user2.address, 0);

      expect(await vaultNFT.ownerOf(0)).to.equal(user2.address);
    });

    it("Should block transfer to non-compliant user", async function () {
      const { vaultNFT, user1, user2 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await expect(
        vaultNFT.connect(user1).transferFrom(user1.address, user2.address, 0)
      ).to.be.reverted;
    });
  });

  describe("Burning", function () {
    it("Should burn asset", async function () {
      const { vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await vaultNFT.burnAsset(0);

      await expect(vaultNFT.ownerOf(0)).to.be.reverted;
    });

    it("Should prevent burning locked asset", async function () {
      const { vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");
      await vaultNFT.lockAsset(0);

      await expect(vaultNFT.burnAsset(0)).to.be.reverted;
    });
  });

  describe("Pause Functionality", function () {
    it("Should pause and unpause contract", async function () {
      const { vaultNFT, owner } = await loadFixture(deployFixture);

      await vaultNFT.pause();
      expect(await vaultNFT.paused()).to.be.true;

      await vaultNFT.unpause();
      expect(await vaultNFT.paused()).to.be.false;
    });

    it("Should prevent operations when paused", async function () {
      const { vaultNFT, user1 } = await loadFixture(deployFixture);

      await vaultNFT.pause();

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await expect(
        vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US")
      ).to.be.reverted;
    });
  });
});


