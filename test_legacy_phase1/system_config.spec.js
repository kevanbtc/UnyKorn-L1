const { expect } = require("chai");
const { ethers } = require("hardhat");
const { loadFixture, time } = require("@nomicfoundation/hardhat-network-helpers");

describe("SystemConfig", function () {
  async function deployFixture() {
    const [owner, vaultAddr, complianceAddr, collateralAddr, stablecoinAddr, fractionalAddr, treasury, oracle] = await ethers.getSigners();

    const SystemConfig = await ethers.getContractFactory("SystemConfig");
    const systemConfig = await SystemConfig.deploy(owner.address, "1.0.0");

    return { 
      systemConfig, 
      owner, 
      vaultAddr, 
      complianceAddr, 
      collateralAddr, 
      stablecoinAddr, 
      fractionalAddr,
      treasury,
      oracle
    };
  }

  describe("Deployment", function () {
    it("Should set the correct admin", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);
      const ADMIN_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ADMIN_ROLE"));
      expect(await systemConfig.hasRole(ADMIN_ROLE, owner.address)).to.be.true;
    });

    it("Should set initial version", async function () {
      const { systemConfig } = await loadFixture(deployFixture);
      expect(await systemConfig.version()).to.equal("1.0.0");
    });

    it("Should start inactive", async function () {
      const { systemConfig } = await loadFixture(deployFixture);
      expect(await systemConfig.protocolActive()).to.be.false;
    });
  });

  describe("Contract Registration", function () {
    it("Should register core modules", async function () {
      const { systemConfig, owner, vaultAddr, complianceAddr, collateralAddr, stablecoinAddr, fractionalAddr } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).registerCoreModules(
        vaultAddr.address,
        complianceAddr.address,
        collateralAddr.address,
        stablecoinAddr.address,
        fractionalAddr.address
      );

      expect(await systemConfig.getContract("VaultProofNFT")).to.equal(vaultAddr.address);
      expect(await systemConfig.getContract("ComplianceRegistry")).to.equal(complianceAddr.address);
      expect(await systemConfig.getContract("CollateralManager")).to.equal(collateralAddr.address);
      expect(await systemConfig.getContract("UnyUSDStablecoin")).to.equal(stablecoinAddr.address);
      expect(await systemConfig.getContract("FractionalRWA")).to.equal(fractionalAddr.address);
    });

    it("Should register support services", async function () {
      const { systemConfig, owner, treasury, oracle } = await loadFixture(deployFixture);

      const notary = (await ethers.getSigners())[10];
      const liquidator = (await ethers.getSigners())[11];

      await systemConfig.connect(owner).registerSupportServices(
        oracle.address,
        treasury.address,
        notary.address,
        liquidator.address
      );

      expect(await systemConfig.getContract("Oracle")).to.equal(oracle.address);
      expect(await systemConfig.getContract("Treasury")).to.equal(treasury.address);
      expect(await systemConfig.getContract("Notary")).to.equal(notary.address);
      expect(await systemConfig.getContract("Liquidator")).to.equal(liquidator.address);
    });

    it("Should update existing contract address", async function () {
      const { systemConfig, owner, vaultAddr } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).setContract("VaultProofNFT", vaultAddr.address);

      const newVaultAddr = (await ethers.getSigners())[12];
      await systemConfig.connect(owner).setContract("VaultProofNFT", newVaultAddr.address);

      expect(await systemConfig.getContract("VaultProofNFT")).to.equal(newVaultAddr.address);
    });

    it("Should emit ContractRegistered event", async function () {
      const { systemConfig, owner, vaultAddr } = await loadFixture(deployFixture);

      await expect(systemConfig.connect(owner).setContract("VaultProofNFT", vaultAddr.address))
        .to.emit(systemConfig, "ContractRegistered")
        .withArgs("VaultProofNFT", vaultAddr.address);
    });

    it("Should prevent setting zero address", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await expect(
        systemConfig.connect(owner).setContract("VaultProofNFT", ethers.ZeroAddress)
      ).to.be.reverted;
    });
  });

  describe("Version Management", function () {
    it("Should update version", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await expect(systemConfig.connect(owner).setVersion("1.1.0"))
        .to.emit(systemConfig, "VersionUpdated")
        .withArgs("1.0.0", "1.1.0");

      expect(await systemConfig.version()).to.equal("1.1.0");
    });

    it("Should track version history", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).setVersion("1.1.0");
      await systemConfig.connect(owner).setVersion("1.2.0");
      await systemConfig.connect(owner).setVersion("2.0.0");

      const history = await systemConfig.getVersionHistory();
      expect(history).to.include("1.0.0");
      expect(history).to.include("1.1.0");
      expect(history).to.include("1.2.0");
      expect(history).to.include("2.0.0");
    });

    it("Should prevent empty version string", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await expect(
        systemConfig.connect(owner).setVersion("")
      ).to.be.reverted;
    });
  });

  describe("Protocol Activation", function () {
    it("Should activate protocol", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await expect(systemConfig.connect(owner).activateProtocol())
        .to.emit(systemConfig, "ProtocolActivated");

      expect(await systemConfig.protocolActive()).to.be.true;
    });

    it("Should deactivate protocol", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).activateProtocol();
      
      await expect(systemConfig.connect(owner).deactivateProtocol())
        .to.emit(systemConfig, "ProtocolDeactivated");

      expect(await systemConfig.protocolActive()).to.be.false;
    });

    it("Should prevent double activation", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).activateProtocol();

      await expect(
        systemConfig.connect(owner).activateProtocol()
      ).to.be.reverted;
    });

    it("Should prevent deactivation when inactive", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await expect(
        systemConfig.connect(owner).deactivateProtocol()
      ).to.be.reverted;
    });
  });

  describe("Emergency Shutdown", function () {
    it("Should trigger emergency shutdown", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).activateProtocol();

      await expect(systemConfig.connect(owner).emergencyShutdown())
        .to.emit(systemConfig, "EmergencyShutdown");

      expect(await systemConfig.protocolActive()).to.be.false;
      expect(await systemConfig.emergencyMode()).to.be.true;
    });

    it("Should prevent operations during emergency", async function () {
      const { systemConfig, owner, vaultAddr } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).activateProtocol();
      await systemConfig.connect(owner).emergencyShutdown();

      await expect(
        systemConfig.connect(owner).setContract("VaultProofNFT", vaultAddr.address)
      ).to.be.reverted;
    });

    it("Should allow emergency recovery", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).activateProtocol();
      await systemConfig.connect(owner).emergencyShutdown();

      await expect(systemConfig.connect(owner).recoverFromEmergency())
        .to.emit(systemConfig, "EmergencyRecovered");

      expect(await systemConfig.emergencyMode()).to.be.false;
    });
  });

  describe("Parameter Management", function () {
    it("Should set protocol fee", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      const newFee = 100; // 1%
      await expect(systemConfig.connect(owner).setProtocolFee(newFee))
        .to.emit(systemConfig, "ParameterUpdated")
        .withArgs("protocolFee", newFee);

      expect(await systemConfig.protocolFee()).to.equal(newFee);
    });

    it("Should enforce max protocol fee of 5%", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await expect(
        systemConfig.connect(owner).setProtocolFee(600) // 6%
      ).to.be.reverted;
    });

    it("Should set liquidation penalty", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      const newPenalty = 1500; // 15%
      await systemConfig.connect(owner).setLiquidationPenalty(newPenalty);

      expect(await systemConfig.liquidationPenalty()).to.equal(newPenalty);
    });

    it("Should set collateral ratio", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      const newRatio = 15000; // 150%
      await systemConfig.connect(owner).setCollateralRatio(newRatio);

      expect(await systemConfig.minCollateralRatio()).to.equal(newRatio);
    });

    it("Should set max LTV", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      const newLTV = 7500; // 75%
      await systemConfig.connect(owner).setMaxLTV(newLTV);

      expect(await systemConfig.maxLTV()).to.equal(newLTV);
    });

    it("Should set grace period", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      const newPeriod = 48 * 60 * 60; // 48 hours
      await systemConfig.connect(owner).setGracePeriod(newPeriod);

      expect(await systemConfig.gracePeriod()).to.equal(newPeriod);
    });

    it("Should prevent invalid grace period", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await expect(
        systemConfig.connect(owner).setGracePeriod(0)
      ).to.be.reverted;

      await expect(
        systemConfig.connect(owner).setGracePeriod(8 * 24 * 60 * 60) // > 7 days
      ).to.be.reverted;
    });
  });

  describe("Jurisdiction Management", function () {
    it("Should register jurisdiction", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await expect(systemConfig.connect(owner).registerJurisdiction("US", true))
        .to.emit(systemConfig, "JurisdictionRegistered")
        .withArgs("US", true);

      expect(await systemConfig.isJurisdictionAllowed("US")).to.be.true;
    });

    it("Should have default jurisdictions", async function () {
      const { systemConfig } = await loadFixture(deployFixture);

      expect(await systemConfig.isJurisdictionAllowed("US")).to.be.true;
      expect(await systemConfig.isJurisdictionAllowed("GB")).to.be.true;
      expect(await systemConfig.isJurisdictionAllowed("SG")).to.be.true;
      expect(await systemConfig.isJurisdictionAllowed("CH")).to.be.true;
      expect(await systemConfig.isJurisdictionAllowed("AE")).to.be.true;
    });

    it("Should disable jurisdiction", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).registerJurisdiction("US", false);

      expect(await systemConfig.isJurisdictionAllowed("US")).to.be.false;
    });

    it("Should list all jurisdictions", async function () {
      const { systemConfig } = await loadFixture(deployFixture);

      const jurisdictions = await systemConfig.getAllJurisdictions();
      expect(jurisdictions).to.include("US");
      expect(jurisdictions).to.include("GB");
      expect(jurisdictions).to.include("SG");
    });
  });

  describe("Asset Type Registry", function () {
    it("Should register asset type", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      const assetType = "REAL_ESTATE";
      const ipfsCID = "QmAssetType123";

      await expect(systemConfig.connect(owner).registerAssetType(assetType, ipfsCID))
        .to.emit(systemConfig, "AssetTypeRegistered")
        .withArgs(assetType, ipfsCID);

      expect(await systemConfig.getAssetTypeMetadata(assetType)).to.equal(ipfsCID);
    });

    it("Should update asset type metadata", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      const assetType = "COMMODITIES";
      await systemConfig.connect(owner).registerAssetType(assetType, "QmOld");

      const newCID = "QmNew123";
      await systemConfig.connect(owner).registerAssetType(assetType, newCID);

      expect(await systemConfig.getAssetTypeMetadata(assetType)).to.equal(newCID);
    });

    it("Should list all asset types", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).registerAssetType("REAL_ESTATE", "Qm1");
      await systemConfig.connect(owner).registerAssetType("COMMODITIES", "Qm2");
      await systemConfig.connect(owner).registerAssetType("SECURITIES", "Qm3");

      const assetTypes = await systemConfig.getAllAssetTypes();
      expect(assetTypes).to.include("REAL_ESTATE");
      expect(assetTypes).to.include("COMMODITIES");
      expect(assetTypes).to.include("SECURITIES");
    });
  });

  describe("Access Control", function () {
    it("Should prevent non-admin from registering contracts", async function () {
      const { systemConfig, vaultAddr } = await loadFixture(deployFixture);

      const [, , nonAdmin] = await ethers.getSigners();

      await expect(
        systemConfig.connect(nonAdmin).setContract("VaultProofNFT", vaultAddr.address)
      ).to.be.reverted;
    });

    it("Should prevent non-admin from activating protocol", async function () {
      const { systemConfig } = await loadFixture(deployFixture);

      const [, , nonAdmin] = await ethers.getSigners();

      await expect(
        systemConfig.connect(nonAdmin).activateProtocol()
      ).to.be.reverted;
    });

    it("Should prevent non-admin from setting parameters", async function () {
      const { systemConfig } = await loadFixture(deployFixture);

      const [, , nonAdmin] = await ethers.getSigners();

      await expect(
        systemConfig.connect(nonAdmin).setProtocolFee(100)
      ).to.be.reverted;
    });

    it("Should prevent non-admin from emergency shutdown", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).activateProtocol();

      const [, , nonAdmin] = await ethers.getSigners();

      await expect(
        systemConfig.connect(nonAdmin).emergencyShutdown()
      ).to.be.reverted;
    });
  });

  describe("Pause Functionality", function () {
    it("Should pause contract", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).pause();
      expect(await systemConfig.paused()).to.be.true;
    });

    it("Should unpause contract", async function () {
      const { systemConfig, owner } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).pause();
      await systemConfig.connect(owner).unpause();
      
      expect(await systemConfig.paused()).to.be.false;
    });

    it("Should prevent operations when paused", async function () {
      const { systemConfig, owner, vaultAddr } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).pause();

      await expect(
        systemConfig.connect(owner).setContract("VaultProofNFT", vaultAddr.address)
      ).to.be.reverted;
    });
  });

  describe("Contract Discovery", function () {
    it("Should return zero address for unregistered contract", async function () {
      const { systemConfig } = await loadFixture(deployFixture);

      expect(await systemConfig.getContract("NonExistent")).to.equal(ethers.ZeroAddress);
    });

    it("Should return contract address after registration", async function () {
      const { systemConfig, owner, vaultAddr } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).setContract("VaultProofNFT", vaultAddr.address);

      expect(await systemConfig.getContract("VaultProofNFT")).to.equal(vaultAddr.address);
    });

    it("Should list all registered contracts", async function () {
      const { systemConfig, owner, vaultAddr, complianceAddr, collateralAddr } = await loadFixture(deployFixture);

      await systemConfig.connect(owner).setContract("VaultProofNFT", vaultAddr.address);
      await systemConfig.connect(owner).setContract("ComplianceRegistry", complianceAddr.address);
      await systemConfig.connect(owner).setContract("CollateralManager", collateralAddr.address);

      const contracts = await systemConfig.getAllContracts();
      expect(contracts).to.include("VaultProofNFT");
      expect(contracts).to.include("ComplianceRegistry");
      expect(contracts).to.include("CollateralManager");
    });
  });

  describe("Integration Readiness", function () {
    it("Should verify protocol is ready for activation", async function () {
      const { systemConfig, owner, vaultAddr, complianceAddr, collateralAddr, stablecoinAddr, fractionalAddr, treasury, oracle } = await loadFixture(deployFixture);

      // Register all core modules
      await systemConfig.connect(owner).registerCoreModules(
        vaultAddr.address,
        complianceAddr.address,
        collateralAddr.address,
        stablecoinAddr.address,
        fractionalAddr.address
      );

      // Register support services
      const notary = (await ethers.getSigners())[10];
      const liquidator = (await ethers.getSigners())[11];
      await systemConfig.connect(owner).registerSupportServices(
        oracle.address,
        treasury.address,
        notary.address,
        liquidator.address
      );

      // Now activation should succeed
      await expect(systemConfig.connect(owner).activateProtocol()).to.not.be.reverted;
    });
  });
});


