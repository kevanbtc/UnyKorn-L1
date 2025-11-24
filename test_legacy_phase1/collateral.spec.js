const { expect } = require("chai");
const { ethers } = require("hardhat");
const { loadFixture, time } = require("@nomicfoundation/hardhat-network-helpers");

describe("CollateralManager", function () {
  async function deployFixture() {
    const [owner, treasury, oracle, user1, user2] = await ethers.getSigners();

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

    // Deploy UnyUSDStablecoin
    const UnyUSDStablecoin = await ethers.getContractFactory("UnyUSDStablecoin");
    const stablecoin = await UnyUSDStablecoin.deploy(owner.address, treasury.address);

    // Deploy CollateralManager
    const CollateralManager = await ethers.getContractFactory("CollateralManager");
    const collateral = await CollateralManager.deploy(
      owner.address,
      treasury.address
    );
    
    // Set contract addresses via setters
    await collateral.setAssetNFT(await vaultNFT.getAddress());
    await collateral.setComplianceRegistry(await compliance.getAddress());
    await collateral.setStablecoin(await stablecoin.getAddress());

    // Grant MINTER_ROLE to CollateralManager
    const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
    await stablecoin.grantRole(MINTER_ROLE, await collateral.getAddress());

    // Grant ORACLE_ROLE
    const ORACLE_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ORACLE_ROLE"));
    await collateral.grantRole(ORACLE_ROLE, oracle.address);

    // Setup user compliance
    const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
    await compliance.updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
    await compliance.updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);

    return { collateral, vaultNFT, stablecoin, compliance, owner, treasury, oracle, user1, user2 };
  }

  describe("Deployment", function () {
    it("Should set correct addresses", async function () {
      const { collateral, vaultNFT, stablecoin, compliance, treasury } = await loadFixture(deployFixture);

      expect(await collateral.vaultNFT()).to.equal(await vaultNFT.getAddress());
      expect(await collateral.stablecoin()).to.equal(await stablecoin.getAddress());
      expect(await collateral.complianceRegistry()).to.equal(await compliance.getAddress());
      expect(await collateral.treasury()).to.equal(treasury.address);
    });

    it("Should have correct default parameters", async function () {
      const { collateral } = await loadFixture(deployFixture);

      expect(await collateral.MIN_COLLATERAL_RATIO()).to.equal(12000); // 120%
      expect(await collateral.MAX_BORROW_RATIO()).to.equal(8000); // 80%
      expect(await collateral.LIQUIDATION_PENALTY()).to.equal(1000); // 10%
      expect(await collateral.GRACE_PERIOD()).to.equal(24 * 60 * 60); // 24 hours
    });
  });

  describe("Asset Locking", function () {
    it("Should lock RWA asset", async function () {
      const { collateral, vaultNFT, user1 } = await loadFixture(deployFixture);

      // Mint NFT to user
      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("100000"); // $100k
      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      // User approves CollateralManager
      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);

      // Lock asset
      await expect(collateral.connect(user1).lockAsset(0))
        .to.emit(collateral, "AssetLocked")
        .withArgs(0, user1.address, valuationUSD);

      const vault = await collateral.vaults(0);
      expect(vault.owner).to.equal(user1.address);
      expect(vault.collateralValue).to.equal(valuationUSD);
    });

    it("Should fail to lock without NFT ownership", async function () {
      const { collateral, vaultNFT, user1, user2 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await expect(collateral.connect(user2).lockAsset(0)).to.be.reverted;
    });

    it("Should fail to lock without approval", async function () {
      const { collateral, vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await expect(collateral.connect(user1).lockAsset(0)).to.be.reverted;
    });
  });

  describe("Borrowing", function () {
    it("Should borrow stablecoin against locked asset", async function () {
      const { collateral, vaultNFT, stablecoin, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("100000"); // $100k
      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAsset(0);

      // Borrow 80% of collateral value
      const borrowAmount = ethers.parseEther("80000");
      await expect(collateral.connect(user1).borrow(0, borrowAmount))
        .to.emit(collateral, "Borrowed")
        .withArgs(0, user1.address, borrowAmount);

      expect(await stablecoin.balanceOf(user1.address)).to.equal(borrowAmount);

      const vault = await collateral.vaults(0);
      expect(vault.debt).to.equal(borrowAmount);
    });

    it("Should enforce max borrow ratio", async function () {
      const { collateral, vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("100000");
      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAsset(0);

      // Try to borrow 85% (exceeds MAX_BORROW_RATIO of 80%)
      const borrowAmount = ethers.parseEther("85000");
      await expect(collateral.connect(user1).borrow(0, borrowAmount)).to.be.reverted;
    });

    it("Should allow multiple borrow transactions within limit", async function () {
      const { collateral, vaultNFT, stablecoin, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("100000");
      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAsset(0);

      // Borrow in two transactions
      await collateral.connect(user1).borrow(0, ethers.parseEther("40000"));
      await collateral.connect(user1).borrow(0, ethers.parseEther("30000"));

      expect(await stablecoin.balanceOf(user1.address)).to.equal(ethers.parseEther("70000"));
    });

    it("Should combine lock and borrow in one transaction", async function () {
      const { collateral, vaultNFT, stablecoin, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("100000");
      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);

      const borrowAmount = ethers.parseEther("50000");
      await collateral.connect(user1).lockAndBorrow(0, borrowAmount);

      expect(await stablecoin.balanceOf(user1.address)).to.equal(borrowAmount);

      const vault = await collateral.vaults(0);
      expect(vault.collateralValue).to.equal(valuationUSD);
      expect(vault.debt).to.equal(borrowAmount);
    });
  });

  describe("Repayment", function () {
    it("Should repay debt", async function () {
      const { collateral, vaultNFT, stablecoin, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("100000");
      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAsset(0);

      const borrowAmount = ethers.parseEther("50000");
      await collateral.connect(user1).borrow(0, borrowAmount);

      // Repay half
      const repayAmount = ethers.parseEther("25000");
      await stablecoin.connect(user1).approve(await collateral.getAddress(), repayAmount);
      
      await expect(collateral.connect(user1).repay(0, repayAmount))
        .to.emit(collateral, "Repaid")
        .withArgs(0, user1.address, repayAmount);

      const vault = await collateral.vaults(0);
      expect(vault.debt).to.equal(ethers.parseEther("25000"));
    });

    it("Should fully repay debt", async function () {
      const { collateral, vaultNFT, stablecoin, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("100000");
      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAsset(0);

      const borrowAmount = ethers.parseEther("50000");
      await collateral.connect(user1).borrow(0, borrowAmount);

      await stablecoin.connect(user1).approve(await collateral.getAddress(), borrowAmount);
      await collateral.connect(user1).repay(0, borrowAmount);

      const vault = await collateral.vaults(0);
      expect(vault.debt).to.equal(0);
    });
  });

  describe("Asset Unlocking", function () {
    it("Should unlock asset after full repayment", async function () {
      const { collateral, vaultNFT, stablecoin, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("100000");
      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAndBorrow(0, ethers.parseEther("50000"));

      await stablecoin.connect(user1).approve(await collateral.getAddress(), ethers.parseEther("50000"));
      await collateral.connect(user1).repay(0, ethers.parseEther("50000"));

      await expect(collateral.connect(user1).unlock(0))
        .to.emit(collateral, "AssetUnlocked")
        .withArgs(0, user1.address);

      expect(await vaultNFT.ownerOf(0)).to.equal(user1.address);
    });

    it("Should fail to unlock with outstanding debt", async function () {
      const { collateral, vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("100000");
      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAndBorrow(0, ethers.parseEther("50000"));

      await expect(collateral.connect(user1).unlock(0)).to.be.reverted;
    });
  });

  describe("Valuation Updates", function () {
    it("Should update collateral valuation", async function () {
      const { collateral, vaultNFT, oracle, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("100000");
      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAsset(0);

      const newValuation = ethers.parseEther("120000");
      await expect(collateral.connect(oracle).updateValuation(0, newValuation))
        .to.emit(collateral, "ValuationUpdated")
        .withArgs(0, newValuation);

      const vault = await collateral.vaults(0);
      expect(vault.collateralValue).to.equal(newValuation);
    });

    it("Should require ORACLE_ROLE for valuation updates", async function () {
      const { collateral, vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAsset(0);

      await expect(
        collateral.connect(user1).updateValuation(0, ethers.parseEther("120000"))
      ).to.be.reverted;
    });
  });

  describe("Liquidation", function () {
    it("Should queue liquidation for undercollateralized position", async function () {
      const { collateral, vaultNFT, oracle, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      const valuationUSD = ethers.parseEther("100000");
      await vaultNFT.mintVaultProof(user1.address, proofCID, valuationUSD, "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAndBorrow(0, ethers.parseEther("80000"));

      // Drop valuation below 120% threshold
      const newValuation = ethers.parseEther("90000");
      await collateral.connect(oracle).updateValuation(0, newValuation);

      // Queue liquidation
      await expect(collateral.queueLiquidation(0))
        .to.emit(collateral, "LiquidationQueued");

      const vault = await collateral.vaults(0);
      expect(vault.liquidationQueued).to.be.true;
    });

    it("Should enforce grace period before liquidation execution", async function () {
      const { collateral, vaultNFT, oracle, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAndBorrow(0, ethers.parseEther("80000"));

      await collateral.connect(oracle).updateValuation(0, ethers.parseEther("90000"));
      await collateral.queueLiquidation(0);

      // Try to liquidate immediately (should fail)
      await expect(collateral.liquidate(0)).to.be.reverted;
    });

    it("Should execute liquidation after grace period", async function () {
      const { collateral, vaultNFT, treasury, oracle, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAndBorrow(0, ethers.parseEther("80000"));

      await collateral.connect(oracle).updateValuation(0, ethers.parseEther("90000"));
      await collateral.queueLiquidation(0);

      // Wait for grace period
      await time.increase(25 * 60 * 60); // 25 hours

      await expect(collateral.liquidate(0))
        .to.emit(collateral, "AssetLiquidated");

      // NFT should be transferred to treasury
      expect(await vaultNFT.ownerOf(0)).to.equal(treasury.address);
    });

    it("Should apply liquidation penalty", async function () {
      const { collateral, vaultNFT, oracle, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAndBorrow(0, ethers.parseEther("80000"));

      await collateral.connect(oracle).updateValuation(0, ethers.parseEther("90000"));
      await collateral.queueLiquidation(0);
      await time.increase(25 * 60 * 60);

      const vaultBefore = await collateral.vaults(0);
      const debtBefore = vaultBefore.debt;

      await collateral.liquidate(0);

      // 10% penalty should be added
      const expectedDebt = debtBefore + (debtBefore * BigInt(1000) / BigInt(10000));
      
      const vaultAfter = await collateral.vaults(0);
      expect(vaultAfter.debt).to.be.closeTo(expectedDebt, ethers.parseEther("1"));
    });

    it("Should prevent liquidation of healthy positions", async function () {
      const { collateral, vaultNFT, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await collateral.connect(user1).lockAndBorrow(0, ethers.parseEther("50000"));

      await expect(collateral.queueLiquidation(0)).to.be.reverted;
    });
  });

  describe("TVL and Debt Tracking", function () {
    it("Should track total value locked", async function () {
      const { collateral, vaultNFT, user1, user2 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");
      await vaultNFT.mintVaultProof(user2.address, proofCID, ethers.parseEther("150000"), "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await vaultNFT.connect(user2).approve(await collateral.getAddress(), 1);

      await collateral.connect(user1).lockAsset(0);
      await collateral.connect(user2).lockAsset(1);

      expect(await collateral.totalCollateralLocked()).to.equal(ethers.parseEther("250000"));
    });

    it("Should track total debt", async function () {
      const { collateral, vaultNFT, user1, user2 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");
      await vaultNFT.mintVaultProof(user2.address, proofCID, ethers.parseEther("150000"), "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);
      await vaultNFT.connect(user2).approve(await collateral.getAddress(), 1);

      await collateral.connect(user1).lockAndBorrow(0, ethers.parseEther("50000"));
      await collateral.connect(user2).lockAndBorrow(1, ethers.parseEther("80000"));

      expect(await collateral.totalDebt()).to.equal(ethers.parseEther("130000"));
    });
  });

  describe("Access Control", function () {
    it("Should prevent non-ORACLE from updating valuations", async function () {
      const { collateral, user1 } = await loadFixture(deployFixture);

      await expect(
        collateral.connect(user1).updateValuation(0, ethers.parseEther("120000"))
      ).to.be.reverted;
    });

    it("Should allow ADMIN to pause contract", async function () {
      const { collateral, owner } = await loadFixture(deployFixture);

      await collateral.connect(owner).pause();
      expect(await collateral.paused()).to.be.true;
    });

    it("Should prevent operations when paused", async function () {
      const { collateral, vaultNFT, owner, user1 } = await loadFixture(deployFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProof"));
      await vaultNFT.mintVaultProof(user1.address, proofCID, ethers.parseEther("100000"), "US");

      await vaultNFT.connect(user1).approve(await collateral.getAddress(), 0);

      await collateral.connect(owner).pause();

      await expect(collateral.connect(user1).lockAsset(0)).to.be.reverted;
    });
  });
});


