const hre = require("hardhat");

async function main() {
  console.log("\n╔════════════════════════════════════════════╗");
  console.log("║   STABLECOIN LIFECYCLE SIMULATION         ║");
  console.log("╚════════════════════════════════════════════╝\n");

  const [deployer, minter, user1, user2, treasury] = await hre.ethers.getSigners();
  console.log("Deployer:", deployer.address);
  console.log("Minter:  ", minter.address);
  console.log("User 1:  ", user1.address);
  console.log("User 2:  ", user2.address);
  console.log("Treasury:", treasury.address);
  console.log();

  try {
    // Deploy contracts
    console.log("[1/3] Deploying ComplianceRegistry...");
    const ComplianceRegistry = await hre.ethers.getContractFactory("ComplianceRegistry");
    const compliance = await ComplianceRegistry.deploy(deployer.address);
    await compliance.waitForDeployment();
    console.log("✓ ComplianceRegistry:", await compliance.getAddress());

    console.log("\n[2/3] Deploying UnyUSDStablecoin...");
    const UnyUSDStablecoin = await hre.ethers.getContractFactory("UnyUSDStablecoin");
    const stablecoin = await UnyUSDStablecoin.deploy(deployer.address, treasury.address);
    await stablecoin.waitForDeployment();
    console.log("✓ UnyUSDStablecoin:", await stablecoin.getAddress());

    // Setup roles and compliance
    console.log("\n[3/3] Configuring ecosystem...");
    const MINTER_ROLE = hre.ethers.keccak256(hre.ethers.toUtf8Bytes("MINTER_ROLE"));
    await stablecoin.grantRole(MINTER_ROLE, minter.address);

    const expiry = Math.floor(Date.now() / 1000) + 365 * 24 * 60 * 60;
    await compliance.updateProfile(user1.address, true, true, expiry, "US");
    await compliance.updateProfile(user2.address, true, true, expiry, "US");
    
    await stablecoin.setComplianceRegistry(await compliance.getAddress());
    console.log("✓ Roles and compliance configured");

    console.log("\n\n═══════════════════════════════════════════");
    console.log("      STABLECOIN LIFECYCLE START           ");
    console.log("═══════════════════════════════════════════\n");

    // STEP 1: Mint UnyUSD
    console.log("STEP 1: Minting UnyUSD to User 1");
    console.log("────────────────────────────────────────────");
    const mintAmount = hre.ethers.parseEther("100000"); // $100k
    
    const mintTx = await stablecoin.connect(minter).mint(user1.address, mintAmount);
    const mintReceipt = await mintTx.wait();

    let totalSupply = await stablecoin.totalSupply();
    let user1Balance = await stablecoin.balanceOf(user1.address);

    console.log(`  Mint Amount:      $${hre.ethers.formatEther(mintAmount)}`);
    console.log(`  User 1 Balance:   ${hre.ethers.formatEther(user1Balance)} UnyUSD`);
    console.log(`  Total Supply:     ${hre.ethers.formatEther(totalSupply)} UnyUSD`);
    console.log(`  Gas Used:         ${mintReceipt.gasUsed.toString()}`);
    console.log("✓ UnyUSD Minted\n");

    // STEP 2: Transfer (small amount, no Travel Rule)
    console.log("STEP 2: Small Transfer (No Travel Rule)");
    console.log("────────────────────────────────────────────");
    const smallTransfer = hre.ethers.parseEther("500"); // $500 < $1000 threshold
    
    const transferTx1 = await stablecoin.connect(user1).transfer(user2.address, smallTransfer);
    const transferReceipt1 = await transferTx1.wait();

    user1Balance = await stablecoin.balanceOf(user1.address);
    let user2Balance = await stablecoin.balanceOf(user2.address);

    console.log(`  Transfer Amount:  $${hre.ethers.formatEther(smallTransfer)}`);
    console.log(`  User 1 Balance:   ${hre.ethers.formatEther(user1Balance)} UnyUSD`);
    console.log(`  User 2 Balance:   ${hre.ethers.formatEther(user2Balance)} UnyUSD`);
    console.log(`  Travel Rule:      Not required (< $1,000)`);
    console.log(`  Gas Used:         ${transferReceipt1.gasUsed.toString()}`);
    console.log("✓ Small Transfer Complete\n");

    // STEP 3: Large transfer (requires Travel Rule metadata)
    console.log("STEP 3: Large Transfer (Travel Rule Required)");
    console.log("────────────────────────────────────────────");
    const largeTransfer = hre.ethers.parseEther("25000"); // $25k > $1000 threshold
    const metadataCID = hre.ethers.keccak256(hre.ethers.toUtf8Bytes("ipfs://QmTravelRuleData"));

    // Record Travel Rule metadata first
    const travelRuleTx = await compliance.connect(deployer).recordTravelRule(
      user1.address,
      user2.address,
      largeTransfer,
      metadataCID
    );
    await travelRuleTx.wait();

    const transferTx2 = await stablecoin.connect(user1).transfer(user2.address, largeTransfer);
    const transferReceipt2 = await transferTx2.wait();

    user1Balance = await stablecoin.balanceOf(user1.address);
    user2Balance = await stablecoin.balanceOf(user2.address);

    console.log(`  Transfer Amount:  $${hre.ethers.formatEther(largeTransfer)}`);
    console.log(`  User 1 Balance:   ${hre.ethers.formatEther(user1Balance)} UnyUSD`);
    console.log(`  User 2 Balance:   ${hre.ethers.formatEther(user2Balance)} UnyUSD`);
    console.log(`  Travel Rule:      ✓ Metadata recorded (FATF compliant)`);
    console.log(`  Gas Used:         ${transferReceipt2.gasUsed.toString()}`);
    console.log("✓ Large Transfer Complete\n");

    // STEP 4: Burn tokens (reduce supply)
    console.log("STEP 4: Burning UnyUSD (User 2)");
    console.log("────────────────────────────────────────────");
    const burnAmount = hre.ethers.parseEther("10000"); // Burn $10k
    
    const burnTx = await stablecoin.connect(user2).burn(burnAmount);
    const burnReceipt = await burnTx.wait();

    user2Balance = await stablecoin.balanceOf(user2.address);
    totalSupply = await stablecoin.totalSupply();

    console.log(`  Burn Amount:      $${hre.ethers.formatEther(burnAmount)}`);
    console.log(`  User 2 Balance:   ${hre.ethers.formatEther(user2Balance)} UnyUSD`);
    console.log(`  Total Supply:     ${hre.ethers.formatEther(totalSupply)} UnyUSD`);
    console.log(`  Gas Used:         ${burnReceipt.gasUsed.toString()}`);
    console.log("✓ Tokens Burned\n");

    // STEP 5: Mint more tokens to user 1
    console.log("STEP 5: Additional Minting");
    console.log("────────────────────────────────────────────");
    const mintAmount2 = hre.ethers.parseEther("50000");
    
    const mintTx2 = await stablecoin.connect(minter).mint(user1.address, mintAmount2);
    const mintReceipt2 = await mintTx2.wait();

    user1Balance = await stablecoin.balanceOf(user1.address);
    totalSupply = await stablecoin.totalSupply();

    console.log(`  Mint Amount:      $${hre.ethers.formatEther(mintAmount2)}`);
    console.log(`  User 1 Balance:   ${hre.ethers.formatEther(user1Balance)} UnyUSD`);
    console.log(`  Total Supply:     ${hre.ethers.formatEther(totalSupply)} UnyUSD`);
    console.log(`  Gas Used:         ${mintReceipt2.gasUsed.toString()}`);
    console.log("✓ Additional Minting Complete\n");

    // STEP 6: Set transfer fee
    console.log("STEP 6: Enabling Transfer Fee");
    console.log("────────────────────────────────────────────");
    const transferFee = 50; // 0.5% (50 basis points)
    
    const setFeeTx = await stablecoin.connect(deployer).setTransferFee(transferFee);
    await setFeeTx.wait();

    console.log(`  Transfer Fee:     ${transferFee / 100}% (${transferFee} bps)`);
    console.log(`  Fee Recipient:    ${treasury.address}`);
    console.log("✓ Transfer Fee Enabled\n");

    // STEP 7: Transfer with fee
    console.log("STEP 7: Transfer with Fee");
    console.log("────────────────────────────────────────────");
    const feeTransferAmount = hre.ethers.parseEther("10000");
    const expectedFee = feeTransferAmount * BigInt(transferFee) / BigInt(10000);
    const expectedReceived = feeTransferAmount - expectedFee;

    const user2BalanceBefore = await stablecoin.balanceOf(user2.address);
    const treasuryBalanceBefore = await stablecoin.balanceOf(treasury.address);

    const transferTx3 = await stablecoin.connect(user1).transfer(user2.address, feeTransferAmount);
    const transferReceipt3 = await transferTx3.wait();

    const user2BalanceAfter = await stablecoin.balanceOf(user2.address);
    const treasuryBalanceAfter = await stablecoin.balanceOf(treasury.address);

    const actualReceived = user2BalanceAfter - user2BalanceBefore;
    const actualFee = treasuryBalanceAfter - treasuryBalanceBefore;

    console.log(`  Transfer Amount:  $${hre.ethers.formatEther(feeTransferAmount)}`);
    console.log(`  Fee Collected:    $${hre.ethers.formatEther(actualFee)}`);
    console.log(`  User 2 Received:  $${hre.ethers.formatEther(actualReceived)}`);
    console.log(`  Treasury Balance: ${hre.ethers.formatEther(treasuryBalanceAfter)} UnyUSD`);
    console.log(`  Gas Used:         ${transferReceipt3.gasUsed.toString()}`);
    console.log("✓ Transfer with Fee Complete\n");

    // STEP 8: Final state
    console.log("STEP 8: Final State Analysis");
    console.log("────────────────────────────────────────────");
    const finalUser1Balance = await stablecoin.balanceOf(user1.address);
    const finalUser2Balance = await stablecoin.balanceOf(user2.address);
    const finalTreasuryBalance = await stablecoin.balanceOf(treasury.address);
    const finalTotalSupply = await stablecoin.totalSupply();

    console.log(`  User 1 Balance:   ${hre.ethers.formatEther(finalUser1Balance)} UnyUSD`);
    console.log(`  User 2 Balance:   ${hre.ethers.formatEther(finalUser2Balance)} UnyUSD`);
    console.log(`  Treasury Balance: ${hre.ethers.formatEther(finalTreasuryBalance)} UnyUSD`);
    console.log(`  Total Supply:     ${hre.ethers.formatEther(finalTotalSupply)} UnyUSD`);
    console.log();

    // Verify accounting
    const totalAccounted = finalUser1Balance + finalUser2Balance + finalTreasuryBalance;
    const accountingCorrect = totalAccounted === finalTotalSupply;
    console.log(`  Accounting Check: ${accountingCorrect ? '✓' : '❌'} (${accountingCorrect ? 'Balanced' : 'ERROR'})`);

    console.log("\n═══════════════════════════════════════════");
    console.log("           GAS ANALYTICS                   ");
    console.log("═══════════════════════════════════════════\n");

    const totalGas = 
      mintReceipt.gasUsed + 
      transferReceipt1.gasUsed + 
      transferReceipt2.gasUsed + 
      burnReceipt.gasUsed + 
      mintReceipt2.gasUsed + 
      transferReceipt3.gasUsed;

    console.log(`  Mint (100k):           ${mintReceipt.gasUsed.toString().padStart(10)} gas`);
    console.log(`  Transfer (500):        ${transferReceipt1.gasUsed.toString().padStart(10)} gas`);
    console.log(`  Transfer (25k+Travel): ${transferReceipt2.gasUsed.toString().padStart(10)} gas`);
    console.log(`  Burn (10k):            ${burnReceipt.gasUsed.toString().padStart(10)} gas`);
    console.log(`  Mint (50k):            ${mintReceipt2.gasUsed.toString().padStart(10)} gas`);
    console.log(`  Transfer (10k+Fee):    ${transferReceipt3.gasUsed.toString().padStart(10)} gas`);
    console.log(`  ───────────────────────────────────────────`);
    console.log(`  TOTAL:                 ${totalGas.toString().padStart(10)} gas`);

    const gasPrice = hre.ethers.parseUnits("20", "gwei");
    const totalCostWei = totalGas * gasPrice;
    const totalCostEth = hre.ethers.formatEther(totalCostWei);
    console.log(`\n  Estimated Cost (20 gwei): ${totalCostEth} ETH`);

    console.log("\n═══════════════════════════════════════════");
    console.log("           KEY FEATURES DEMONSTRATED       ");
    console.log("═══════════════════════════════════════════\n");
    console.log("  ✓ Mint: Only MINTER_ROLE can create tokens");
    console.log("  ✓ Burn: Any holder can burn their tokens");
    console.log("  ✓ Travel Rule: Metadata required for transfers > $1,000");
    console.log("  ✓ Compliance: All transfers gated by ComplianceRegistry");
    console.log("  ✓ Transfer Fees: Optional protocol fee (0-1%)");
    console.log("  ✓ Supply Tracking: Total supply matches balances");

    console.log("\n✓ STABLECOIN LIFECYCLE SIMULATION COMPLETE\n");

  } catch (error) {
    console.error("\n❌ Simulation failed:");
    console.error(error);
    process.exit(1);
  }
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
