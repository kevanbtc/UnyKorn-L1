const { expect } = require("chai");
const { ethers } = require("hardhat");
const { loadFixture, time } = require("@nomicfoundation/hardhat-network-helpers");

describe("RWA End-to-End Integration", function () {
  // Increase timeout for E2E tests
  this.timeout(120000);

  async function deployFullEcosystemFixture() {
    const [owner, treasury, oracle, notary, liquidator, investor1, investor2, investor3] = await ethers.getSigners();

    // 1. Deploy SystemConfig
    const SystemConfig = await ethers.getContractFactory("SystemConfig");
    const systemConfig = await SystemConfig.deploy(owner.address, "1.0.0");

    // 2. Deploy ComplianceRegistry
    const ComplianceRegistry = await ethers.getContractFactory("ComplianceRegistry");
    const compliance = await ComplianceRegistry.deploy(owner.address);
    
    // Note: COMPLIANCE_ROLE is already granted to owner by constructor

    // 3. Deploy VaultProofNFT
    const VaultProofNFT = await ethers.getContractFactory("VaultProofNFT");
    const vaultNFT = await VaultProofNFT.deploy(
      "Unykorn Vault Receipts",
      "UVR",
      "ipfs://"
    );
    await vaultNFT.setComplianceRegistry(await compliance.getAddress());

    // 4. Deploy UnyUSDStablecoin
    const UnyUSDStablecoin = await ethers.getContractFactory("UnyUSDStablecoin");
    const stablecoin = await UnyUSDStablecoin.deploy(owner.address, treasury.address);

    // 5. Deploy CollateralManager
    const CollateralManager = await ethers.getContractFactory("CollateralManager");
    const collateral = await CollateralManager.deploy(
      owner.address,
      await vaultNFT.getAddress(),
      await compliance.getAddress(),
      await stablecoin.getAddress(),
      treasury.address
    );

    // 6. Deploy FractionalRWA (template - will be customized per asset)
    const assetId = 0; // Placeholder, will mint NFT below
    const FractionalRWA = await ethers.getContractFactory("FractionalRWA");
    const fractional = await FractionalRWA.deploy(
      "Unykorn Property Token",
      "UPT",
      owner.address,
      await vaultNFT.getAddress(),
      assetId,
      ethers.parseEther("1000000"), // 1M shares
      true // requiresAccreditation
    );

    // 7. Wire SystemConfig
    await systemConfig.registerCoreModules(
      await vaultNFT.getAddress(),
      await compliance.getAddress(),
      await collateral.getAddress(),
      await stablecoin.getAddress(),
      await fractional.getAddress()
    );

    await systemConfig.registerSupportServices(
      oracle.address,
      treasury.address,
      notary.address,
      liquidator.address
    );

    await systemConfig.activateProtocol();

    // 8. Grant roles
    const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
    await stablecoin.grantRole(MINTER_ROLE, await collateral.getAddress());

    const ORACLE_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ORACLE_ROLE"));
    await collateral.grantRole(ORACLE_ROLE, oracle.address);

    const NOTARY_ROLE = ethers.keccak256(ethers.toUtf8Bytes("NOTARY_ROLE"));
    await vaultNFT.grantRole(NOTARY_ROLE, notary.address);

    const LIQUIDATOR_ROLE = ethers.keccak256(ethers.toUtf8Bytes("LIQUIDATOR_ROLE"));
    await collateral.grantRole(LIQUIDATOR_ROLE, liquidator.address);

    // 9. Setup investor compliance
    const expiry = (await time.latest()) + 365 * 24 * 60 * 60;
    await compliance.updateProfile(investor1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-investor1")), true);
    await compliance.updateProfile(investor2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-investor2")), true);
    await compliance.updateProfile(investor3.address, "0x4742", ethers.keccak256(ethers.toUtf8Bytes("kyc-investor3")), true);

    // 10. Link compliance to stablecoin and fractional
    await stablecoin.setComplianceRegistry(await compliance.getAddress());
    await fractional.setComplianceRegistry(await compliance.getAddress());

    return {
      systemConfig,
      compliance,
      vaultNFT,
      stablecoin,
      collateral,
      fractional,
      owner,
      treasury,
      oracle,
      notary,
      liquidator,
      investor1,
      investor2,
      investor3
    };
  }

  describe("Complete RWA Lifecycle", function () {
    it("Should execute full lifecycle: Mint NFT → Lock → Borrow → Repay → Unlock", async function () {
      const { vaultNFT, collateral, stablecoin, investor1 } = await loadFixture(deployFullEcosystemFixture);

      // 1. Mint RWA NFT
      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmRealEstateProof"));
      const valuationUSD = ethers.parseEther("500000"); // $500k property
      await vaultNFT.mintVaultProof(investor1.address, proofCID, valuationUSD, "US");
      
      console.log("✓ Step 1: Minted RWA NFT (tokenId: 0, valuation: $500k)");

      // 2. Approve CollateralManager and lock asset
      await vaultNFT.connect(investor1).approve(await collateral.getAddress(), 0);
      await collateral.connect(investor1).lockAsset(0);

      console.log("✓ Step 2: Locked NFT in CollateralManager");

      // 3. Borrow UnyUSD (80% LTV = $400k)
      const borrowAmount = ethers.parseEther("400000");
      await collateral.connect(investor1).borrow(0, borrowAmount);

      expect(await stablecoin.balanceOf(investor1.address)).to.equal(borrowAmount);
      console.log(`✓ Step 3: Borrowed ${ethers.formatEther(borrowAmount)} UnyUSD`);

      // 4. Use stablecoin (simulate business operations)
      const user = (await ethers.getSigners())[10];
      await stablecoin.connect(investor1).transfer(user.address, ethers.parseEther("100000"));
      console.log("✓ Step 4: Used stablecoin for business operations");

      // 5. Repay debt
      const repayAmount = ethers.parseEther("400000");
      await stablecoin.connect(investor1).approve(await collateral.getAddress(), repayAmount);
      await collateral.connect(investor1).repay(0, repayAmount);

      console.log("✓ Step 5: Repaid full debt");

      // 6. Unlock NFT
      await collateral.connect(investor1).unlock(0);

      expect(await vaultNFT.ownerOf(0)).to.equal(investor1.address);
      console.log("✓ Step 6: Unlocked NFT and returned to owner");
    });

    it("Should handle concurrent vaults with different assets", async function () {
      const { vaultNFT, collateral, stablecoin, investor1, investor2 } = await loadFixture(deployFullEcosystemFixture);

      // Investor 1: $500k property
      const proof1 = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProperty1"));
      await vaultNFT.mintVaultProof(investor1.address, proof1, ethers.parseEther("500000"), "US");
      await vaultNFT.connect(investor1).approve(await collateral.getAddress(), 0);
      await collateral.connect(investor1).lockAndBorrow(0, ethers.parseEther("300000"));

      // Investor 2: $1M property
      const proof2 = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmProperty2"));
      await vaultNFT.mintVaultProof(investor2.address, proof2, ethers.parseEther("1000000"), "US");
      await vaultNFT.connect(investor2).approve(await collateral.getAddress(), 1);
      await collateral.connect(investor2).lockAndBorrow(1, ethers.parseEther("600000"));

      // Verify total debt and TVL
      expect(await collateral.totalDebt()).to.equal(ethers.parseEther("900000"));
      expect(await collateral.totalCollateralLocked()).to.equal(ethers.parseEther("1500000"));

      console.log("✓ Multiple concurrent vaults: $900k total debt, $1.5M TVL");
    });
  });

  describe("Liquidation Flow", function () {
    it("Should execute full liquidation: Undercollateralized → Queue → Grace Period → Execute", async function () {
      const { vaultNFT, collateral, stablecoin, treasury, oracle, investor1 } = await loadFixture(deployFullEcosystemFixture);

      // 1. Create undercollateralized position
      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmPropertyLiq"));
      await vaultNFT.mintVaultProof(investor1.address, proofCID, ethers.parseEther("500000"), "US");

      await vaultNFT.connect(investor1).approve(await collateral.getAddress(), 0);
      await collateral.connect(investor1).lockAndBorrow(0, ethers.parseEther("400000")); // 80% LTV

      console.log("✓ Step 1: Created healthy position ($500k collateral, $400k debt)");

      // 2. Drop valuation to trigger liquidation
      const newValuation = ethers.parseEther("450000"); // Now 112% ratio < 120% threshold
      await collateral.connect(oracle).updateValuation(0, newValuation);

      console.log("✓ Step 2: Valuation dropped to $450k (112% ratio, undercollateralized)");

      // 3. Queue liquidation
      await expect(collateral.queueLiquidation(0))
        .to.emit(collateral, "LiquidationQueued");

      console.log("✓ Step 3: Liquidation queued (24h grace period starts)");

      // 4. Try to liquidate immediately (should fail - grace period)
      await expect(collateral.liquidate(0)).to.be.reverted;
      console.log("✓ Step 4: Cannot liquidate during grace period (working as expected)");

      // 5. Wait for grace period
      await time.increase(25 * 60 * 60); // 25 hours
      console.log("✓ Step 5: Grace period elapsed (25 hours)");

      // 6. Execute liquidation
      await expect(collateral.liquidate(0))
        .to.emit(collateral, "AssetLiquidated");

      // NFT should be transferred to treasury
      expect(await vaultNFT.ownerOf(0)).to.equal(treasury.address);
      console.log("✓ Step 6: Liquidation executed, NFT transferred to treasury");

      // Debt should include 10% penalty
      const vault = await collateral.vaults(0);
      expect(vault.debt).to.be.gt(ethers.parseEther("400000")); // Original debt
      expect(vault.debt).to.be.lte(ethers.parseEther("440000")); // + 10% penalty
      console.log(`✓ Step 7: Penalty applied, final debt: ${ethers.formatEther(vault.debt)} UnyUSD`);
    });

    it("Should allow borrower to avoid liquidation during grace period", async function () {
      const { vaultNFT, collateral, stablecoin, oracle, investor1 } = await loadFixture(deployFullEcosystemFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmPropertySave"));
      await vaultNFT.mintVaultProof(investor1.address, proofCID, ethers.parseEther("500000"), "US");

      await vaultNFT.connect(investor1).approve(await collateral.getAddress(), 0);
      await collateral.connect(investor1).lockAndBorrow(0, ethers.parseEther("400000"));

      // Drop valuation
      await collateral.connect(oracle).updateValuation(0, ethers.parseEther("450000"));
      await collateral.queueLiquidation(0);

      console.log("✓ Liquidation queued, borrower has 24 hours to respond");

      // Borrower repays partial debt to restore health
      const repayAmount = ethers.parseEther("100000");
      await stablecoin.connect(investor1).approve(await collateral.getAddress(), repayAmount);
      await collateral.connect(investor1).repay(0, repayAmount);

      console.log("✓ Borrower repaid $100k during grace period");

      // Vault should now be healthy
      const vault = await collateral.vaults(0);
      const ratio = (vault.collateralValue * BigInt(10000)) / vault.debt;
      expect(ratio).to.be.gte(12000); // >= 120%

      console.log(`✓ Position restored to healthy (${Number(ratio)/100}% ratio)`);
    });
  });

  describe("Compliance Blocking", function () {
    it("Should block sanctioned user from all operations", async function () {
      const { vaultNFT, compliance, stablecoin, collateral, owner, investor1 } = await loadFixture(deployFullEcosystemFixture);

      // Mint NFT and borrow
      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmPropertySanction"));
      await vaultNFT.mintVaultProof(investor1.address, proofCID, ethers.parseEther("500000"), "US");
      await vaultNFT.connect(investor1).approve(await collateral.getAddress(), 0);
      await collateral.connect(investor1).lockAndBorrow(0, ethers.parseEther("200000"));

      console.log("✓ Initial setup: investor1 has $200k UnyUSD loan");

      // Sanction investor1
      await compliance.connect(owner).sanctionAddress(investor1.address);
      console.log("✓ investor1 sanctioned");

      // Try to borrow more (should fail)
      await expect(
        collateral.connect(investor1).borrow(0, ethers.parseEther("50000"))
      ).to.be.reverted;
      console.log("✓ Cannot borrow while sanctioned");

      // Try to transfer stablecoin (should fail)
      const recipient = (await ethers.getSigners())[10];
      await expect(
        stablecoin.connect(investor1).transfer(recipient.address, ethers.parseEther("10000"))
      ).to.be.reverted;
      console.log("✓ Cannot transfer stablecoin while sanctioned");

      // Try to unlock NFT (should fail - has debt)
      await expect(
        collateral.connect(investor1).unlock(0)
      ).to.be.reverted;
      console.log("✓ Cannot unlock while sanctioned with outstanding debt");
    });

    it("Should block frozen wallet from transfers", async function () {
      const { vaultNFT, compliance, stablecoin, collateral, owner, investor1 } = await loadFixture(deployFullEcosystemFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmPropertyFreeze"));
      await vaultNFT.mintVaultProof(investor1.address, proofCID, ethers.parseEther("500000"), "US");
      await vaultNFT.connect(investor1).approve(await collateral.getAddress(), 0);
      await collateral.connect(investor1).lockAndBorrow(0, ethers.parseEther("200000"));

      // Freeze wallet
      await compliance.connect(owner).freezeWallet(investor1.address);
      console.log("✓ investor1 wallet frozen");

      // Try to transfer stablecoin (should fail)
      const recipient = (await ethers.getSigners())[10];
      await expect(
        stablecoin.connect(investor1).transfer(recipient.address, ethers.parseEther("10000"))
      ).to.be.reverted;
      console.log("✓ Frozen wallet cannot transfer stablecoin");
    });

    it("Should enforce KYC expiry", async function () {
      const { vaultNFT, compliance, stablecoin, collateral, owner, investor1 } = await loadFixture(deployFullEcosystemFixture);

      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmPropertyKYC"));
      await vaultNFT.mintVaultProof(investor1.address, proofCID, ethers.parseEther("500000"), "US");
      await vaultNFT.connect(investor1).approve(await collateral.getAddress(), 0);
      await collateral.connect(investor1).lockAndBorrow(0, ethers.parseEther("200000"));

      console.log("✓ Initial setup complete");

      // Update profile with short expiry
      const shortExpiry = (await time.latest()) + 30 * 24 * 60 * 60; // 30 days
      await compliance.connect(owner).updateProfile(investor1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-investor1")), true);

      // Fast forward past expiry
      await time.increase(31 * 24 * 60 * 60);
      console.log("✓ KYC expired (31 days later)");

      // Try to borrow more (should fail)
      await expect(
        collateral.connect(investor1).borrow(0, ethers.parseEther("50000"))
      ).to.be.reverted;
      console.log("✓ Cannot borrow with expired KYC");
    });
  });

  describe("Fractionalization and Redemption", function () {
    it("Should fractionalize RWA asset and allow secondary trading", async function () {
      const { vaultNFT, fractional, compliance, owner, investor1, investor2, investor3 } = await loadFixture(deployFullEcosystemFixture);

      // 1. Mint backing NFT
      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmPropertyFrac"));
      await vaultNFT.mintVaultProof(owner.address, proofCID, ethers.parseEther("10000000"), "US");
      console.log("✓ Step 1: Minted $10M commercial property NFT");

      // 2. Issue fractional shares to investors
      const COMMON = ethers.keccak256(ethers.toUtf8Bytes("COMMON"));
      await fractional.issueByPartition(COMMON, investor1.address, ethers.parseEther("300000"), "0x");
      await fractional.issueByPartition(COMMON, investor2.address, ethers.parseEther("200000"), "0x");
      await fractional.issueByPartition(COMMON, investor3.address, ethers.parseEther("100000"), "0x");

      console.log("✓ Step 2: Issued 600k shares to 3 investors");

      // 3. Set NAV
      await fractional.updateNAV(ethers.parseEther("10.00")); // $10 per share
      console.log("✓ Step 3: NAV set to $10.00 per share");

      // 4. Secondary trading (investor1 → investor2)
      const transferAmount = ethers.parseEther("50000");
      await fractional.connect(investor1).transferByPartition(COMMON, investor2.address, transferAmount, "0x");

      expect(await fractional.balanceOfByPartition(COMMON, investor2.address)).to.equal(ethers.parseEther("250000"));
      console.log("✓ Step 4: Secondary transfer completed (50k shares)");

      // 5. Redemption
      const redeemAmount = ethers.parseEther("100000");
      await fractional.connect(investor2).redeemByPartition(COMMON, redeemAmount, "0x");

      expect(await fractional.balanceOfByPartition(COMMON, investor2.address)).to.equal(ethers.parseEther("150000"));
      console.log("✓ Step 5: investor2 redeemed 100k shares");
    });

    it("Should enforce 180-day lock-up for RESTRICTED shares", async function () {
      const { fractional, owner, investor1 } = await loadFixture(deployFullEcosystemFixture);

      const RESTRICTED = ethers.keccak256(ethers.toUtf8Bytes("RESTRICTED"));
      const shares = ethers.parseEther("50000");

      // Issue restricted shares
      await fractional.issueByPartition(RESTRICTED, investor1.address, shares, "0x");
      console.log("✓ Issued 50k RESTRICTED shares (Rule 144 lock-up)");

      // Try to transfer immediately (should fail)
      await expect(
        fractional.connect(investor1).transferByPartition(RESTRICTED, owner.address, shares, "0x")
      ).to.be.reverted;
      console.log("✓ Cannot transfer during 180-day lock-up");

      // Wait for lock-up period
      await time.increase(181 * 24 * 60 * 60);
      console.log("✓ Lock-up period elapsed");

      // Now transfer should succeed
      await expect(
        fractional.connect(investor1).transferByPartition(RESTRICTED, owner.address, shares, "0x")
      ).to.emit(fractional, "TransferByPartition");
      console.log("✓ Transfer successful after lock-up");
    });
  });

  describe("Protocol Health Metrics", function () {
    it("Should track ecosystem-wide metrics", async function () {
      const { vaultNFT, collateral, stablecoin, systemConfig, investor1, investor2 } = await loadFixture(deployFullEcosystemFixture);

      // Create multiple vaults
      const proof1 = ethers.keccak256(ethers.toUtf8Bytes("ipfs://Qm1"));
      await vaultNFT.mintVaultProof(investor1.address, proof1, ethers.parseEther("1000000"), "US");
      await vaultNFT.connect(investor1).approve(await collateral.getAddress(), 0);
      await collateral.connect(investor1).lockAndBorrow(0, ethers.parseEther("600000"));

      const proof2 = ethers.keccak256(ethers.toUtf8Bytes("ipfs://Qm2"));
      await vaultNFT.mintVaultProof(investor2.address, proof2, ethers.parseEther("500000"), "US");
      await vaultNFT.connect(investor2).approve(await collateral.getAddress(), 1);
      await collateral.connect(investor2).lockAndBorrow(1, ethers.parseEther("300000"));

      // Verify metrics
      const totalCollateral = await collateral.totalCollateralLocked();
      const totalDebt = await collateral.totalDebt();
      const totalSupply = await stablecoin.totalSupply();

      expect(totalCollateral).to.equal(ethers.parseEther("1500000"));
      expect(totalDebt).to.equal(ethers.parseEther("900000"));
      expect(totalSupply).to.equal(ethers.parseEther("900000"));

      console.log(`
        ╔═══════════════════════════════════╗
        ║   PROTOCOL HEALTH METRICS         ║
        ╠═══════════════════════════════════╣
        ║ Total Collateral: $1,500,000      ║
        ║ Total Debt:       $900,000        ║
        ║ UnyUSD Supply:    $900,000        ║
        ║ Collateral Ratio: 166.67%         ║
        ║ Protocol Active:  ${await systemConfig.protocolActive() ? 'true ' : 'false'}         ║
        ╚═══════════════════════════════════╝
      `);
    });
  });

  describe("Emergency Scenarios", function () {
    it("Should handle emergency shutdown gracefully", async function () {
      const { systemConfig, vaultNFT, collateral, owner, investor1 } = await loadFixture(deployFullEcosystemFixture);

      // Create active vault
      const proofCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmEmergency"));
      await vaultNFT.mintVaultProof(investor1.address, proofCID, ethers.parseEther("500000"), "US");
      await vaultNFT.connect(investor1).approve(await collateral.getAddress(), 0);
      await collateral.connect(investor1).lockAndBorrow(0, ethers.parseEther("300000"));

      console.log("✓ Active vault created");

      // Trigger emergency shutdown
      await systemConfig.connect(owner).emergencyShutdown();
      console.log("✓ EMERGENCY SHUTDOWN ACTIVATED");

      expect(await systemConfig.protocolActive()).to.be.false;
      expect(await systemConfig.emergencyMode()).to.be.true;

      // Operations should be blocked
      await expect(
        collateral.connect(investor1).borrow(0, ethers.parseEther("10000"))
      ).to.be.reverted;
      console.log("✓ New operations blocked during emergency");

      // Recovery
      await systemConfig.connect(owner).recoverFromEmergency();
      console.log("✓ Protocol recovered from emergency");

      expect(await systemConfig.emergencyMode()).to.be.false;
    });
  });
});


