const { expect } = require("chai");
const { ethers } = require("hardhat");
const { loadFixture, time } = require("@nomicfoundation/hardhat-network-helpers");

describe("UnyUSDStablecoin", function () {
  async function deployFixture() {
    const [owner, treasury, minter, user1, user2, user3] = await ethers.getSigners();

    // Deploy ComplianceRegistry
    const ComplianceRegistry = await ethers.getContractFactory("ComplianceRegistry");
    const compliance = await ComplianceRegistry.deploy(owner.address);
    
    // Note: COMPLIANCE_ROLE is already granted to owner by constructor

    // Deploy UnyUSDStablecoin
    const UnyUSDStablecoin = await ethers.getContractFactory("UnyUSDStablecoin");
    const stablecoin = await UnyUSDStablecoin.deploy(owner.address, treasury.address);

    // Grant MINTER_ROLE
    const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
    await stablecoin.grantRole(MINTER_ROLE, minter.address);

    // Setup user compliance (already granted above)
    await compliance.updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);
    await compliance.updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);
    await compliance.updateProfile(user3.address, "0x4742", ethers.keccak256(ethers.toUtf8Bytes("kyc-user3")), true);

    return { stablecoin, compliance, owner, treasury, minter, user1, user2, user3 };
  }

  describe("Deployment", function () {
    it("Should set correct name and symbol", async function () {
      const { stablecoin } = await loadFixture(deployFixture);

      expect(await stablecoin.name()).to.equal("Unykorn USD");
      expect(await stablecoin.symbol()).to.equal("UnyUSD");
    });

    it("Should set treasury address", async function () {
      const { stablecoin, treasury } = await loadFixture(deployFixture);

      expect(await stablecoin.treasury()).to.equal(treasury.address);
    });

    it("Should have 18 decimals", async function () {
      const { stablecoin } = await loadFixture(deployFixture);

      expect(await stablecoin.decimals()).to.equal(18);
    });

    it("Should start with zero supply", async function () {
      const { stablecoin } = await loadFixture(deployFixture);

      expect(await stablecoin.totalSupply()).to.equal(0);
    });
  });

  describe("Minting", function () {
    it("Should mint tokens with MINTER_ROLE", async function () {
      const { stablecoin, minter, user1 } = await loadFixture(deployFixture);

      const mintAmount = ethers.parseEther("10000");
      await expect(stablecoin.connect(minter).mint(user1.address, mintAmount))
        .to.emit(stablecoin, "Transfer")
        .withArgs(ethers.ZeroAddress, user1.address, mintAmount);

      expect(await stablecoin.balanceOf(user1.address)).to.equal(mintAmount);
      expect(await stablecoin.totalSupply()).to.equal(mintAmount);
    });

    it("Should fail to mint without MINTER_ROLE", async function () {
      const { stablecoin, user1, user2 } = await loadFixture(deployFixture);

      await expect(
        stablecoin.connect(user1).mint(user2.address, ethers.parseEther("10000"))
      ).to.be.reverted;
    });

    it("Should enforce daily mint limits", async function () {
      const { stablecoin, minter, user1 } = await loadFixture(deployFixture);

      // Default daily limit is $1M per address
      const amount1 = ethers.parseEther("500000");
      const amount2 = ethers.parseEther("600000");

      await stablecoin.connect(minter).mint(user1.address, amount1);

      // Second mint should exceed daily limit
      await expect(
        stablecoin.connect(minter).mint(user1.address, amount2)
      ).to.be.reverted;
    });

    it("Should reset daily mint limit after 24 hours", async function () {
      const { stablecoin, minter, user1 } = await loadFixture(deployFixture);

      const amount = ethers.parseEther("900000");

      await stablecoin.connect(minter).mint(user1.address, amount);

      // Fast forward 25 hours
      await time.increase(25 * 60 * 60);

      // Should allow minting again
      await expect(
        stablecoin.connect(minter).mint(user1.address, amount)
      ).to.not.be.reverted;
    });

    it("Should enforce supply cap", async function () {
      const { stablecoin, minter, owner, user1 } = await loadFixture(deployFixture);

      // Set low supply cap for testing
      const supplyCap = ethers.parseEther("50000");
      await stablecoin.connect(owner).setSupplyCap(supplyCap);

      // Mint up to cap
      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("40000"));

      // Try to exceed cap
      await expect(
        stablecoin.connect(minter).mint(user1.address, ethers.parseEther("15000"))
      ).to.be.reverted;
    });
  });

  describe("Burning", function () {
    it("Should allow users to burn their tokens", async function () {
      const { stablecoin, minter, user1 } = await loadFixture(deployFixture);

      const mintAmount = ethers.parseEther("10000");
      await stablecoin.connect(minter).mint(user1.address, mintAmount);

      const burnAmount = ethers.parseEther("3000");
      await expect(stablecoin.connect(user1).burn(burnAmount))
        .to.emit(stablecoin, "Transfer")
        .withArgs(user1.address, ethers.ZeroAddress, burnAmount);

      expect(await stablecoin.balanceOf(user1.address)).to.equal(ethers.parseEther("7000"));
      expect(await stablecoin.totalSupply()).to.equal(ethers.parseEther("7000"));
    });

    it("Should allow minter to burn tokens via burnFrom", async function () {
      const { stablecoin, minter, user1 } = await loadFixture(deployFixture);

      const mintAmount = ethers.parseEther("10000");
      await stablecoin.connect(minter).mint(user1.address, mintAmount);

      // User approves minter
      await stablecoin.connect(user1).approve(minter.address, ethers.parseEther("5000"));

      await expect(stablecoin.connect(minter).burnFrom(user1.address, ethers.parseEther("5000")))
        .to.emit(stablecoin, "Transfer")
        .withArgs(user1.address, ethers.ZeroAddress, ethers.parseEther("5000"));

      expect(await stablecoin.balanceOf(user1.address)).to.equal(ethers.parseEther("5000"));
    });

    it("Should fail to burn more than balance", async function () {
      const { stablecoin, minter, user1 } = await loadFixture(deployFixture);

      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("1000"));

      await expect(
        stablecoin.connect(user1).burn(ethers.parseEther("2000"))
      ).to.be.reverted;
    });
  });

  describe("Compliance-Gated Transfers", function () {
    it("Should require ComplianceRegistry to be set", async function () {
      const { stablecoin, compliance, owner } = await loadFixture(deployFixture);

      await stablecoin.connect(owner).setComplianceRegistry(await compliance.getAddress());

      expect(await stablecoin.complianceRegistry()).to.equal(await compliance.getAddress());
    });

    it("Should allow transfers between compliant users", async function () {
      const { stablecoin, compliance, minter, owner, user1, user2 } = await loadFixture(deployFixture);

      await stablecoin.connect(owner).setComplianceRegistry(await compliance.getAddress());

      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("10000"));

      await expect(
        stablecoin.connect(user1).transfer(user2.address, ethers.parseEther("1000"))
      ).to.emit(stablecoin, "Transfer");

      expect(await stablecoin.balanceOf(user2.address)).to.equal(ethers.parseEther("1000"));
    });

    it("Should block transfers to non-compliant users", async function () {
      const { stablecoin, compliance, minter, owner, user1 } = await loadFixture(deployFixture);

      await stablecoin.connect(owner).setComplianceRegistry(await compliance.getAddress());

      const [, , , , , nonCompliantUser] = await ethers.getSigners();

      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("10000"));

      await expect(
        stablecoin.connect(user1).transfer(nonCompliantUser.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });

    it("Should block transfers from sanctioned users", async function () {
      const { stablecoin, compliance, minter, owner, user1, user2 } = await loadFixture(deployFixture);

      await stablecoin.connect(owner).setComplianceRegistry(await compliance.getAddress());

      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("10000"));

      // Sanction user1
      await compliance.connect(owner).sanctionAddress(user1.address);

      await expect(
        stablecoin.connect(user1).transfer(user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });

    it("Should block transfers from frozen wallets", async function () {
      const { stablecoin, compliance, minter, owner, user1, user2 } = await loadFixture(deployFixture);

      await stablecoin.connect(owner).setComplianceRegistry(await compliance.getAddress());

      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("10000"));

      // Freeze user1
      await compliance.connect(owner).freezeWallet(user1.address);

      await expect(
        stablecoin.connect(user1).transfer(user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });
  });

  describe("Travel Rule", function () {
    it("Should require metadata for transfers over $1000", async function () {
      const { stablecoin, compliance, minter, owner, user1, user2 } = await loadFixture(deployFixture);

      await stablecoin.connect(owner).setComplianceRegistry(await compliance.getAddress());

      const largeAmount = ethers.parseEther("5000"); // > $1000
      await stablecoin.connect(minter).mint(user1.address, largeAmount);

      const metadataCID = ethers.keccak256(ethers.toUtf8Bytes("ipfs://QmTravelRule123"));

      // Record Travel Rule metadata first
      await compliance.connect(owner).recordTravelRule(
        user1.address,
        user2.address,
        largeAmount,
        metadataCID
      );

      // Transfer should succeed
      await expect(
        stablecoin.connect(user1).transfer(user2.address, largeAmount)
      ).to.emit(stablecoin, "Transfer");
    });

    it("Should allow transfers under $1000 without metadata", async function () {
      const { stablecoin, compliance, minter, owner, user1, user2 } = await loadFixture(deployFixture);

      await stablecoin.connect(owner).setComplianceRegistry(await compliance.getAddress());

      const smallAmount = ethers.parseEther("500"); // < $1000
      await stablecoin.connect(minter).mint(user1.address, smallAmount);

      // No Travel Rule metadata needed
      await expect(
        stablecoin.connect(user1).transfer(user2.address, smallAmount)
      ).to.emit(stablecoin, "Transfer");
    });
  });

  describe("Transfer Fees", function () {
    it("Should apply transfer fees when configured", async function () {
      const { stablecoin, minter, owner, user1, user2, treasury } = await loadFixture(deployFixture);

      // Set 0.5% transfer fee
      await stablecoin.connect(owner).setTransferFee(50); // 50 basis points = 0.5%

      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("10000"));

      const transferAmount = ethers.parseEther("1000");
      await stablecoin.connect(user1).transfer(user2.address, transferAmount);

      const expectedFee = ethers.parseEther("5"); // 0.5% of 1000
      const expectedReceived = transferAmount - expectedFee;

      expect(await stablecoin.balanceOf(user2.address)).to.equal(expectedReceived);
      expect(await stablecoin.balanceOf(treasury.address)).to.equal(expectedFee);
    });

    it("Should enforce maximum transfer fee of 1%", async function () {
      const { stablecoin, owner } = await loadFixture(deployFixture);

      // Try to set 2% fee (exceeds 1% max)
      await expect(
        stablecoin.connect(owner).setTransferFee(200)
      ).to.be.reverted;
    });

    it("Should allow zero transfer fee", async function () {
      const { stablecoin, minter, owner, user1, user2 } = await loadFixture(deployFixture);

      await stablecoin.connect(owner).setTransferFee(0);

      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("10000"));

      const transferAmount = ethers.parseEther("1000");
      await stablecoin.connect(user1).transfer(user2.address, transferAmount);

      expect(await stablecoin.balanceOf(user2.address)).to.equal(transferAmount);
    });
  });

  describe("Blacklist", function () {
    it("Should blacklist addresses", async function () {
      const { stablecoin, owner, user1 } = await loadFixture(deployFixture);

      await stablecoin.connect(owner).blacklist(user1.address);

      expect(await stablecoin.blacklisted(user1.address)).to.be.true;
    });

    it("Should prevent blacklisted addresses from transferring", async function () {
      const { stablecoin, minter, owner, user1, user2 } = await loadFixture(deployFixture);

      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("10000"));

      await stablecoin.connect(owner).blacklist(user1.address);

      await expect(
        stablecoin.connect(user1).transfer(user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });

    it("Should prevent transfers to blacklisted addresses", async function () {
      const { stablecoin, minter, owner, user1, user2 } = await loadFixture(deployFixture);

      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("10000"));

      await stablecoin.connect(owner).blacklist(user2.address);

      await expect(
        stablecoin.connect(user1).transfer(user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });

    it("Should allow unblacklisting addresses", async function () {
      const { stablecoin, minter, owner, user1, user2 } = await loadFixture(deployFixture);

      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("10000"));

      await stablecoin.connect(owner).blacklist(user1.address);
      await stablecoin.connect(owner).unblacklist(user1.address);

      expect(await stablecoin.blacklisted(user1.address)).to.be.false;

      await expect(
        stablecoin.connect(user1).transfer(user2.address, ethers.parseEther("1000"))
      ).to.not.be.reverted;
    });
  });

  describe("Pause Functionality", function () {
    it("Should pause and unpause contract", async function () {
      const { stablecoin, owner } = await loadFixture(deployFixture);

      await stablecoin.connect(owner).pause();
      expect(await stablecoin.paused()).to.be.true;

      await stablecoin.connect(owner).unpause();
      expect(await stablecoin.paused()).to.be.false;
    });

    it("Should prevent operations when paused", async function () {
      const { stablecoin, minter, owner, user1 } = await loadFixture(deployFixture);

      await stablecoin.connect(owner).pause();

      await expect(
        stablecoin.connect(minter).mint(user1.address, ethers.parseEther("10000"))
      ).to.be.reverted;
    });
  });

  describe("Supply Cap Management", function () {
    it("Should update supply cap", async function () {
      const { stablecoin, owner } = await loadFixture(deployFixture);

      const newCap = ethers.parseEther("200000000"); // $200M
      await stablecoin.connect(owner).setSupplyCap(newCap);

      expect(await stablecoin.supplyCap()).to.equal(newCap);
    });

    it("Should prevent setting supply cap below current supply", async function () {
      const { stablecoin, minter, owner, user1 } = await loadFixture(deployFixture);

      await stablecoin.connect(minter).mint(user1.address, ethers.parseEther("50000"));

      await expect(
        stablecoin.connect(owner).setSupplyCap(ethers.parseEther("40000"))
      ).to.be.reverted;
    });
  });

  describe("Access Control", function () {
    it("Should prevent non-ADMIN from setting compliance registry", async function () {
      const { stablecoin, compliance, user1 } = await loadFixture(deployFixture);

      await expect(
        stablecoin.connect(user1).setComplianceRegistry(await compliance.getAddress())
      ).to.be.reverted;
    });

    it("Should prevent non-ADMIN from blacklisting", async function () {
      const { stablecoin, user1, user2 } = await loadFixture(deployFixture);

      await expect(
        stablecoin.connect(user1).blacklist(user2.address)
      ).to.be.reverted;
    });

    it("Should prevent non-ADMIN from setting transfer fee", async function () {
      const { stablecoin, user1 } = await loadFixture(deployFixture);

      await expect(
        stablecoin.connect(user1).setTransferFee(50)
      ).to.be.reverted;
    });
  });

  describe("Emergency Recovery", function () {
    it("Should allow ADMIN to recover stuck tokens", async function () {
      const { stablecoin, owner, treasury } = await loadFixture(deployFixture);

      // Simulate stuck ERC20 tokens (different token sent to stablecoin contract)
      const MockToken = await ethers.getContractFactory("UnyUSDStablecoin");
      const mockToken = await MockToken.deploy(owner.address, treasury.address);
      
      const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
      await mockToken.grantRole(MINTER_ROLE, owner.address);

      await mockToken.mint(await stablecoin.getAddress(), ethers.parseEther("1000"));

      await expect(
        stablecoin.connect(owner).recoverERC20(
          await mockToken.getAddress(),
          treasury.address,
          ethers.parseEther("1000")
        )
      ).to.emit(mockToken, "Transfer");
    });
  });
});


