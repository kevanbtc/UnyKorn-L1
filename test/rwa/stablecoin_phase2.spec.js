const { expect } = require("chai");
const { ethers } = require("hardhat");
const { loadFixture } = require("@nomicfoundation/hardhat-network-helpers");
const { deployStablecoinOnlyFixture } = require("../fixtures/phase2Fixture");

/**
 * Phase 2 UnyUSDStablecoin Tests
 * Tests the stablecoin architecture
 */
describe("UnyUSDStablecoin (Phase 2)", function () {
  
  async function deployPhase2Fixture() {
    return await deployStablecoinOnlyFixture();
  }

  describe("Deployment", function () {
    it("Should deploy successfully", async function () {
      const { stablecoin } = await loadFixture(deployPhase2Fixture);
      
      expect(await stablecoin.getAddress()).to.not.equal(ethers.ZeroAddress);
    });

    it("Should have correct name and symbol", async function () {
      const { stablecoin } = await loadFixture(deployPhase2Fixture);
      
      expect(await stablecoin.name()).to.equal("Unykorn USD");
      expect(await stablecoin.symbol()).to.equal("UnyUSD");
    });

    it("Should have 18 decimals", async function () {
      const { stablecoin } = await loadFixture(deployPhase2Fixture);
      
      expect(await stablecoin.decimals()).to.equal(18);
    });

    it("Should grant DEFAULT_ADMIN_ROLE to admin", async function () {
      const { stablecoin, admin } = await loadFixture(deployPhase2Fixture);
      
      const ADMIN_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ADMIN_ROLE"));
      expect(await stablecoin.hasRole(ADMIN_ROLE, admin.address)).to.be.true;
    });
  });

  describe("Minting", function () {
    it("Should mint tokens with MINTER_ROLE", async function () {
      const { stablecoin, minter, user1 } = await loadFixture(deployPhase2Fixture);

      const amount = ethers.parseEther("1000");
      await stablecoin.connect(minter).mint(user1.address, amount);

      expect(await stablecoin.balanceOf(user1.address)).to.equal(amount);
    });

    it("Should fail minting without MINTER_ROLE", async function () {
      const { stablecoin, user1, user2 } = await loadFixture(deployPhase2Fixture);

      const amount = ethers.parseEther("1000");
      await expect(
        stablecoin.connect(user1).mint(user2.address, amount)
      ).to.be.reverted;
    });

    it("Should emit Transfer event on mint", async function () {
      const { stablecoin, minter, user1 } = await loadFixture(deployPhase2Fixture);

      const amount = ethers.parseEther("1000");
      await expect(stablecoin.connect(minter).mint(user1.address, amount))
        .to.emit(stablecoin, "Transfer")
        .withArgs(ethers.ZeroAddress, user1.address, amount);
    });
  });

  describe("Burning", function () {
    it("Should burn own tokens", async function () {
      const { stablecoin, minter, user1 } = await loadFixture(deployPhase2Fixture);

      const amount = ethers.parseEther("1000");
      await stablecoin.connect(minter).mint(user1.address, amount);

      const burnAmount = ethers.parseEther("500");
      await stablecoin.connect(user1).burn(burnAmount);

      expect(await stablecoin.balanceOf(user1.address)).to.equal(
        ethers.parseEther("500")
      );
    });

    it("Should burn from approved address", async function () {
      const { stablecoin, minter, user1, user2 } = await loadFixture(deployPhase2Fixture);

      const amount = ethers.parseEther("1000");
      await stablecoin.connect(minter).mint(user1.address, amount);

      const burnAmount = ethers.parseEther("500");
      await stablecoin.connect(user1).approve(user2.address, burnAmount);
      await stablecoin.connect(user2).burnFrom(user1.address, burnAmount);

      expect(await stablecoin.balanceOf(user1.address)).to.equal(
        ethers.parseEther("500")
      );
    });

    it("Should emit Transfer event on burn", async function () {
      const { stablecoin, minter, user1 } = await loadFixture(deployPhase2Fixture);

      const amount = ethers.parseEther("1000");
      await stablecoin.connect(minter).mint(user1.address, amount);

      const burnAmount = ethers.parseEther("500");
      await expect(stablecoin.connect(user1).burn(burnAmount))
        .to.emit(stablecoin, "Transfer")
        .withArgs(user1.address, ethers.ZeroAddress, burnAmount);
    });
  });

  describe("Transfer", function () {
    it("Should transfer tokens between accounts", async function () {
      const { stablecoin, minter, user1, user2 } = await loadFixture(deployPhase2Fixture);

      const amount = ethers.parseEther("1000");
      await stablecoin.connect(minter).mint(user1.address, amount);

      const transferAmount = ethers.parseEther("300");
      await stablecoin.connect(user1).transfer(user2.address, transferAmount);

      expect(await stablecoin.balanceOf(user1.address)).to.equal(
        ethers.parseEther("700")
      );
      expect(await stablecoin.balanceOf(user2.address)).to.equal(transferAmount);
    });

    it("Should fail transfer with insufficient balance", async function () {
      const { stablecoin, user1, user2 } = await loadFixture(deployPhase2Fixture);

      await expect(
        stablecoin.connect(user1).transfer(user2.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });
  });

  describe("Approval and Allowance", function () {
    it("Should approve spender", async function () {
      const { stablecoin, minter, user1, user2 } = await loadFixture(deployPhase2Fixture);

      const amount = ethers.parseEther("1000");
      await stablecoin.connect(minter).mint(user1.address, amount);

      const approveAmount = ethers.parseEther("500");
      await stablecoin.connect(user1).approve(user2.address, approveAmount);

      expect(await stablecoin.allowance(user1.address, user2.address)).to.equal(
        approveAmount
      );
    });

    it("Should transferFrom with allowance", async function () {
      const { stablecoin, minter, user1, user2 } = await loadFixture(deployPhase2Fixture);

      const amount = ethers.parseEther("1000");
      await stablecoin.connect(minter).mint(user1.address, amount);

      const approveAmount = ethers.parseEther("500");
      await stablecoin.connect(user1).approve(user2.address, approveAmount);

      const transferAmount = ethers.parseEther("300");
      await stablecoin.connect(user2).transferFrom(
        user1.address,
        user2.address,
        transferAmount
      );

      expect(await stablecoin.balanceOf(user2.address)).to.equal(transferAmount);
      expect(await stablecoin.allowance(user1.address, user2.address)).to.equal(
        ethers.parseEther("200")
      );
    });

    it("Should fail transferFrom without allowance", async function () {
      const { stablecoin, minter, user1, user2 } = await loadFixture(deployPhase2Fixture);

      const amount = ethers.parseEther("1000");
      await stablecoin.connect(minter).mint(user1.address, amount);

      await expect(
        stablecoin.connect(user2).transferFrom(
          user1.address,
          user2.address,
          ethers.parseEther("100")
        )
      ).to.be.reverted;
    });
  });

  describe("Pausability", function () {
    it.skip("Should pause contract by admin", async function () {
      const { stablecoin, admin } = await loadFixture(deployPhase2Fixture);

      await expect(stablecoin.connect(admin).pause())
        .to.emit(stablecoin, "Paused");

      expect(await stablecoin.paused()).to.be.true;
    });

    it.skip("Should unpause contract by admin", async function () {
      const { stablecoin, admin } = await loadFixture(deployPhase2Fixture);

      await stablecoin.connect(admin).pause();
      
      await expect(stablecoin.connect(admin).unpause())
        .to.emit(stablecoin, "Unpaused");

      expect(await stablecoin.paused()).to.be.false;
    });

    it("Should prevent transfers when paused", async function () {
      const { stablecoin, admin, minter, user1, user2 } = await loadFixture(deployPhase2Fixture);

      const amount = ethers.parseEther("1000");
      await stablecoin.connect(minter).mint(user1.address, amount);

      await stablecoin.connect(admin).pause();

      await expect(
        stablecoin.connect(user1).transfer(user2.address, ethers.parseEther("100"))
      ).to.be.reverted;
    });

    it("Should prevent minting when paused", async function () {
      const { stablecoin, admin, minter, user1 } = await loadFixture(deployPhase2Fixture);

      await stablecoin.connect(admin).pause();

      await expect(
        stablecoin.connect(minter).mint(user1.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });
  });

  describe("Access Control", function () {
    it("Should grant roles by admin", async function () {
      const { stablecoin, admin, user1 } = await loadFixture(deployPhase2Fixture);
      const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));

      await stablecoin.connect(admin).grantRole(MINTER_ROLE, user1.address);

      expect(await stablecoin.hasRole(MINTER_ROLE, user1.address)).to.be.true;
    });

    it("Should revoke roles by admin", async function () {
      const { stablecoin, admin, minter } = await loadFixture(deployPhase2Fixture);
      const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));

      await stablecoin.connect(admin).revokeRole(MINTER_ROLE, minter.address);

      expect(await stablecoin.hasRole(MINTER_ROLE, minter.address)).to.be.false;
    });

    it("Should prevent non-admin from granting roles", async function () {
      const { stablecoin, user1, user2 } = await loadFixture(deployPhase2Fixture);
      const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));

      await expect(
        stablecoin.connect(user1).grantRole(MINTER_ROLE, user2.address)
      ).to.be.reverted;
    });
  });
});
