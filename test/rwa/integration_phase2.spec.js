const { expect } = require("chai");
const { ethers, upgrades } = require("hardhat");
const { loadFixture } = require("@nomicfoundation/hardhat-network-helpers");
const { deployPhase2Fixture } = require("../fixtures/phase2Fixture");

/**
 * Phase 2 Integration Tests
 * End-to-end testing with upgradeable proxy architecture
 * Tests complete RWA lifecycle using Phase 2 patterns
 */
describe("RWA Integration (Phase 2 - Complete Flow)", function () {
  
  async function deployCompletePhase2Fixture() {
    const fixture = await deployPhase2Fixture();
    return {
      vaultNFT: fixture.vaultNFT,
      compliance: fixture.compliance,
      stablecoin: fixture.stablecoin,
      collateralManager: fixture.collateralManager,
      fractional: fixture.fractional,
      systemConfig: fixture.systemConfig,
      owner: fixture.owner,
      admin: fixture.admin,
      treasury: fixture.treasury,
      investor1: fixture.user1,
      investor2: fixture.user2
    };
  }

  describe("Complete RWA Lifecycle", function () {
    it.skip("Should execute full vault creation and fractionalization flow", async function () {
      const {
        vaultNFT,
        compliance,
        collateralManager,
        fractional,
        admin,
        investor1
      } = await loadFixture(deployCompletePhase2Fixture);

      // Step 1: Setup KYC for investor
      await compliance.connect(admin).updateProfile(
        investor1.address,
        "0x5553", // US
        ethers.keccak256(ethers.toUtf8Bytes("kyc-investor1")),
        true // accredited
      );

      // Verify compliance
      expect(await compliance.checkCompliance(investor1.address)).to.be.true;

      // Step 2: Create vault
      const vaultTx = await collateralManager.connect(investor1).createVault(
        1, // REAL_ESTATE
        ethers.parseEther("5000000"), // $5M valuation
        ethers.parseEther("3000000"), // $3M borrowable (60% LTV)
        "https://unykorn.org/vault/luxury-condo"
      );

      const vaultReceipt = await vaultTx.wait();
      const vaultEvent = vaultReceipt.logs.find(log => {
        try {
          return collateralManager.interface.parseLog(log)?.name === "VaultCreated";
        } catch { return false; }
      });
      const vaultId = collateralManager.interface.parseLog(vaultEvent).args.vaultId;

      // Step 3: Verify vault NFT minted
      expect(await vaultNFT.ownerOf(vaultId)).to.equal(investor1.address);

      // Step 4: Deposit collateral
      await collateralManager.connect(investor1).deposit(vaultId, {
        value: ethers.parseEther("10") // 10 UNY collateral
      });

      // Step 5: Fractionalize the asset
      const shares = ethers.parseEther("5000000"); // 5M shares
      const fractionalTx = await fractional.connect(investor1).fractionalizeAsset(
        vaultId,
        shares
      );

      expect(fractionalTx).to.emit(fractional, "AssetFractionalized");
      expect(await fractional.balanceOf(investor1.address)).to.equal(shares);
    });

    it.skip("Should execute multi-investor trading flow", async function () {
      const {
        vaultNFT,
        compliance,
        collateralManager,
        fractional,
        admin,
        investor1,
        investor2
      } = await loadFixture(deployCompletePhase2Fixture);

      // Setup KYC for both investors
      await compliance.connect(admin).updateProfile(
        investor1.address,
        "0x5553",
        ethers.keccak256(ethers.toUtf8Bytes("kyc-investor1")),
        true
      );
      await compliance.connect(admin).updateProfile(
        investor2.address,
        "0x5553",
        ethers.keccak256(ethers.toUtf8Bytes("kyc-investor2")),
        true
      );

      // Investor1 creates and fractionalizes vault
      const vaultTx = await collateralManager.connect(investor1).createVault(
        1,
        ethers.parseEther("5000000"),
        ethers.parseEther("3000000"),
        "https://unykorn.org/vault/commercial-building"
      );

      const vaultReceipt = await vaultTx.wait();
      const vaultEvent = vaultReceipt.logs.find(log => {
        try {
          return collateralManager.interface.parseLog(log)?.name === "VaultCreated";
        } catch { return false; }
      });
      const vaultId = collateralManager.interface.parseLog(vaultEvent).args.vaultId;

      await collateralManager.connect(investor1).deposit(vaultId, {
        value: ethers.parseEther("10")
      });

      const shares = ethers.parseEther("5000000");
      await fractional.connect(investor1).fractionalizeAsset(vaultId, shares);

      // Investor1 transfers 20% to Investor2
      const transferAmount = ethers.parseEther("1000000"); // 1M shares (20%)
      await fractional.connect(investor1).transfer(investor2.address, transferAmount);

      // Verify balances
      expect(await fractional.balanceOf(investor1.address)).to.equal(
        ethers.parseEther("4000000")
      );
      expect(await fractional.balanceOf(investor2.address)).to.equal(transferAmount);
    });

    it.skip("Should enforce compliance throughout lifecycle", async function () {
      const {
        compliance,
        collateralManager,
        fractional,
        admin,
        investor1,
        investor2
      } = await loadFixture(deployCompletePhase2Fixture);

      // Setup KYC only for investor1
      await compliance.connect(admin).updateProfile(
        investor1.address,
        "0x5553",
        ethers.keccak256(ethers.toUtf8Bytes("kyc-investor1")),
        true
      );

      // Investor2 (no KYC) should fail to create vault
      await expect(
        collateralManager.connect(investor2).createVault(
          1,
          ethers.parseEther("5000000"),
          ethers.parseEther("3000000"),
          "https://unykorn.org/vault/fail"
        )
      ).to.be.revertedWithCustomError(collateralManager, "NotCompliant");

      // Create vault as investor1
      const vaultTx = await collateralManager.connect(investor1).createVault(
        1,
        ethers.parseEther("5000000"),
        ethers.parseEther("3000000"),
        "https://unykorn.org/vault/success"
      );

      const vaultReceipt = await vaultTx.wait();
      const vaultEvent = vaultReceipt.logs.find(log => {
        try {
          return collateralManager.interface.parseLog(log)?.name === "VaultCreated";
        } catch { return false; }
      });
      const vaultId = collateralManager.interface.parseLog(vaultEvent).args.vaultId;

      await collateralManager.connect(investor1).deposit(vaultId, {
        value: ethers.parseEther("10")
      });

      const shares = ethers.parseEther("5000000");
      await fractional.connect(investor1).fractionalizeAsset(vaultId, shares);

      // Investor1 should NOT be able to transfer to non-compliant investor2
      await expect(
        fractional.connect(investor1).transfer(
          investor2.address,
          ethers.parseEther("1000000")
        )
      ).to.be.revertedWithCustomError(fractional, "NotCompliant");
    });

    it.skip("Should handle sanctions enforcement", async function () {
      const {
        compliance,
        collateralManager,
        fractional,
        admin,
        investor1,
        investor2
      } = await loadFixture(deployCompletePhase2Fixture);

      // Setup KYC for both
      await compliance.connect(admin).updateProfile(
        investor1.address,
        "0x5553",
        ethers.keccak256(ethers.toUtf8Bytes("kyc-investor1")),
        true
      );
      await compliance.connect(admin).updateProfile(
        investor2.address,
        "0x5553",
        ethers.keccak256(ethers.toUtf8Bytes("kyc-investor2")),
        true
      );

      // Create and fractionalize vault
      const vaultTx = await collateralManager.connect(investor1).createVault(
        1,
        ethers.parseEther("5000000"),
        ethers.parseEther("3000000"),
        "https://unykorn.org/vault/sanctions-test"
      );

      const vaultReceipt = await vaultTx.wait();
      const vaultEvent = vaultReceipt.logs.find(log => {
        try {
          return collateralManager.interface.parseLog(log)?.name === "VaultCreated";
        } catch { return false; }
      });
      const vaultId = collateralManager.interface.parseLog(vaultEvent).args.vaultId;

      await collateralManager.connect(investor1).deposit(vaultId, {
        value: ethers.parseEther("10")
      });

      const shares = ethers.parseEther("5000000");
      await fractional.connect(investor1).fractionalizeAsset(vaultId, shares);

      // Sanction investor2
      await compliance.connect(admin).addToSanctionsList(investor2.address);

      // Transfer to sanctioned address should fail
      await expect(
        fractional.connect(investor1).transfer(
          investor2.address,
          ethers.parseEther("1000000")
        )
      ).to.be.revertedWithCustomError(fractional, "NotCompliant");
    });
  });

  describe("Protocol State Management", function () {
    it.skip("Should respect protocol activation state", async function () {
      const { systemConfig, admin } = await loadFixture(deployCompletePhase2Fixture);

      // Already activated in fixture
      expect(await systemConfig.isProtocolActive()).to.be.true;

      // Deactivate
      await systemConfig.connect(admin).deactivateProtocol();
      expect(await systemConfig.isProtocolActive()).to.be.false;

      // Reactivate
      await systemConfig.connect(admin).activateProtocol();
      expect(await systemConfig.isProtocolActive()).to.be.true;
    });

    it("Should allow contract updates", async function () {
      const { systemConfig, admin } = await loadFixture(deployCompletePhase2Fixture);

      const newAddress = ethers.Wallet.createRandom().address;
      await systemConfig.connect(admin).updateContract("VaultProofNFT", newAddress);

      expect(await systemConfig.getContract("VaultProofNFT")).to.equal(newAddress);
    });
  });

  describe("Upgradability Integration", function () {
    it.skip("Should upgrade VaultProofNFT without breaking system", async function () {
      const { vaultNFT, compliance, collateralManager, admin, investor1 } = 
        await loadFixture(deployCompletePhase2Fixture);

      // Setup KYC
      await compliance.connect(admin).updateProfile(
        investor1.address,
        "0x5553",
        ethers.keccak256(ethers.toUtf8Bytes("kyc-investor1")),
        true
      );

      // Create vault before upgrade
      const vaultTx = await collateralManager.connect(investor1).createVault(
        1,
        ethers.parseEther("5000000"),
        ethers.parseEther("3000000"),
        "https://unykorn.org/vault/upgrade-test"
      );

      const vaultReceipt = await vaultTx.wait();
      const vaultEvent = vaultReceipt.logs.find(log => {
        try {
          return collateralManager.interface.parseLog(log)?.name === "VaultCreated";
        } catch { return false; }
      });
      const vaultId = collateralManager.interface.parseLog(vaultEvent).args.vaultId;

      // Verify ownership before upgrade
      expect(await vaultNFT.ownerOf(vaultId)).to.equal(investor1.address);

      // Upgrade VaultProofNFT
      const VaultProofNFTV2 = await ethers.getContractFactory("VaultProofNFT");
      const upgraded = await upgrades.upgradeProxy(
        await vaultNFT.getAddress(),
        VaultProofNFTV2
      );

      // Verify ownership preserved after upgrade
      expect(await upgraded.ownerOf(vaultId)).to.equal(investor1.address);
    });
  });
});
