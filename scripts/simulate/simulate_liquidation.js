const hre = require("hardhat");

async function main() {
  console.log("\n╔════════════════════════════════════════════╗");
  console.log("║   LIQUIDATION SCENARIO SIMULATION         ║");
  console.log("╚════════════════════════════════════════════╝\n");

  const [deployer, borrower, treasury, oracle] = await hre.ethers.getSigners();
  console.log("Deployer:", deployer.address);
  console.log("Borrower:", borrower.address);
  console.log("Treasury:", treasury.address);
  console.log("Oracle:  ", oracle.address);
  console.log();

  try {
    // Deploy contracts
    console.log("[1/5] Deploying ComplianceRegistry...");
    const ComplianceRegistry = await hre.ethers.getContractFactory("ComplianceRegistry");
    const compliance = await ComplianceRegistry.deploy(deployer.address);
    await compliance.waitForDeployment();
    console.log("✓ ComplianceRegistry:", await compliance.getAddress());

    console.log("\n[2/5] Deploying VaultProofNFT...");
    const VaultProofNFT = await hre.ethers.getContractFactory("VaultProofNFT");
    const vaultNFT = await VaultProofNFT.deploy(deployer.address, await compliance.getAddress());
    await vaultNFT.waitForDeployment();
    console.log("✓ VaultProofNFT:", await vaultNFT.getAddress());

    console.log("\n[3/5] Deploying UnyUSDStablecoin...");
    const UnyUSDStablecoin = await hre.ethers.getContractFactory("UnyUSDStablecoin");
    const stablecoin = await UnyUSDStablecoin.deploy(deployer.address, treasury.address);
    await stablecoin.waitForDeployment();
    console.log("✓ UnyUSDStablecoin:", await stablecoin.getAddress());

    console.log("\n[4/5] Deploying CollateralManager...");
    const CollateralManager = await hre.ethers.getContractFactory("CollateralManager");
    const collateral = await CollateralManager.deploy(
      deployer.address,
      await vaultNFT.getAddress(),
      await compliance.getAddress(),
      await stablecoin.getAddress(),
      treasury.address
    );
    await collateral.waitForDeployment();
    console.log("✓ CollateralManager:", await collateral.getAddress());

    // Setup roles and compliance
    console.log("\n[5/5] Configuring ecosystem...");
    const MINTER_ROLE = hre.ethers.keccak256(hre.ethers.toUtf8Bytes("MINTER_ROLE"));
    await stablecoin.grantRole(MINTER_ROLE, await collateral.getAddress());

    const ORACLE_ROLE = hre.ethers.keccak256(hre.ethers.toUtf8Bytes("ORACLE_ROLE"));
    await collateral.grantRole(ORACLE_ROLE, oracle.address);

    const expiry = Math.floor(Date.now() / 1000) + 365 * 24 * 60 * 60;
    await compliance.updateProfile(borrower.address, true, true, expiry, "US");
    await stablecoin.setComplianceRegistry(await compliance.getAddress());
    console.log("✓ Roles and compliance configured");

    console.log("\n\n═══════════════════════════════════════════");
    console.log("       LIQUIDATION SCENARIO START          ");
    console.log("═══════════════════════════════════════════\n");

    // STEP 1: Create healthy position
    console.log("STEP 1: Creating Healthy Position");
    console.log("────────────────────────────────────────────");
    const proofCID = hre.ethers.keccak256(hre.ethers.toUtf8Bytes("ipfs://QmLiquidationTest"));
    const initialValuation = hre.ethers.parseEther("500000"); // $500k
    
    const mintTx = await vaultNFT.mintAsset(borrower.address, proofCID, initialValuation, "US");
    await mintTx.wait();
    console.log(`  Collateral Value: $${hre.ethers.formatEther(initialValuation)}`);

    const approveTx = await vaultNFT.connect(borrower).approve(await collateral.getAddress(), 0);
    await approveTx.wait();

    const borrowAmount = hre.ethers.parseEther("400000"); // 80% LTV
    const lockBorrowTx = await collateral.connect(borrower).lockAndBorrow(0, borrowAmount);
    await lockBorrowTx.wait();

    let vault = await collateral.vaults(0);
    let ratio = (vault.collateralValue * BigInt(10000)) / vault.debt;
    console.log(`  Debt:             $${hre.ethers.formatEther(vault.debt)}`);
    console.log(`  Collateral Ratio: ${Number(ratio)/100}% ✓ (Healthy)`);
    console.log(`  Min Required:     120%`);
    console.log("✓ Healthy Position Created\n");

    // STEP 2: Market crash - collateral value drops
    console.log("STEP 2: Market Event - Collateral Devaluation");
    console.log("────────────────────────────────────────────");
    const newValuation = hre.ethers.parseEther("450000"); // Drop to $450k
    
    const updateTx = await collateral.connect(oracle).updateValuation(0, newValuation);
    await updateTx.wait();

    vault = await collateral.vaults(0);
    ratio = (vault.collateralValue * BigInt(10000)) / vault.debt;
    console.log(`  Previous Value:   $${hre.ethers.formatEther(initialValuation)}`);
    console.log(`  New Value:        $${hre.ethers.formatEther(newValuation)}`);
    console.log(`  Price Change:     -10%`);
    console.log(`  New Ratio:        ${Number(ratio)/100}% ❌ (Undercollateralized)`);
    console.log(`  Min Required:     120%`);
    console.log("✓ Position Now Undercollateralized\n");

    // STEP 3: Queue liquidation
    console.log("STEP 3: Queuing Liquidation");
    console.log("────────────────────────────────────────────");
    const queueTx = await collateral.queueLiquidation(0);
    const queueReceipt = await queueTx.wait();

    vault = await collateral.vaults(0);
    const queueTime = vault.liquidationQueuedAt;
    console.log(`  Queue Time:       ${new Date(Number(queueTime) * 1000).toISOString()}`);
    console.log(`  Grace Period:     24 hours`);
    console.log(`  Gas Used:         ${queueReceipt.gasUsed.toString()}`);
    console.log("✓ Liquidation Queued (Grace period starts)\n");

    // STEP 4: Wait for grace period (simulate)
    console.log("STEP 4: Grace Period (24 Hours)");
    console.log("────────────────────────────────────────────");
    console.log("  Borrower has opportunity to:");
    console.log("    • Repay debt to restore health");
    console.log("    • Add more collateral");
    console.log("    • Negotiate with protocol");
    console.log("\n  ⏳ Simulating 24 hour wait...");
    
    // Advance time 25 hours
    await hre.network.provider.send("evm_increaseTime", [25 * 60 * 60]);
    await hre.network.provider.send("evm_mine");
    
    console.log("  ✓ Grace period elapsed\n");

    // STEP 5: Execute liquidation
    console.log("STEP 5: Executing Liquidation");
    console.log("────────────────────────────────────────────");
    
    const vaultBefore = await collateral.vaults(0);
    const debtBefore = vaultBefore.debt;
    const nftOwnerBefore = await vaultNFT.ownerOf(0);

    const liquidateTx = await collateral.liquidate(0);
    const liquidateReceipt = await liquidateTx.wait();

    const vaultAfter = await collateral.vaults(0);
    const debtAfter = vaultAfter.debt;
    const nftOwnerAfter = await vaultNFT.ownerOf(0);

    const penalty = debtAfter - debtBefore;
    const penaltyPercent = (Number(penalty) / Number(debtBefore)) * 100;

    console.log(`  Debt Before:      $${hre.ethers.formatEther(debtBefore)}`);
    console.log(`  Liquidation Fee:  $${hre.ethers.formatEther(penalty)} (${penaltyPercent.toFixed(1)}%)`);
    console.log(`  Debt After:       $${hre.ethers.formatEther(debtAfter)}`);
    console.log(`  NFT Owner Before: ${nftOwnerBefore}`);
    console.log(`  NFT Owner After:  ${nftOwnerAfter}`);
    console.log(`  Gas Used:         ${liquidateReceipt.gasUsed.toString()}`);
    console.log("✓ Liquidation Executed\n");

    // STEP 6: Final state
    console.log("STEP 6: Final State Analysis");
    console.log("────────────────────────────────────────────");
    const totalCollateral = await collateral.totalCollateralLocked();
    const totalDebt = await collateral.totalDebt();
    const treasuryBalance = await vaultNFT.balanceOf(treasury.address);

    console.log(`  Protocol State:`);
    console.log(`    Total Collateral: $${hre.ethers.formatEther(totalCollateral)}`);
    console.log(`    Total Debt:       $${hre.ethers.formatEther(totalDebt)}`);
    console.log(`    Treasury NFTs:    ${treasuryBalance.toString()}`);
    console.log();
    console.log(`  Liquidated Position:`);
    console.log(`    Borrower:         Lost collateral`);
    console.log(`    Treasury:         Acquired NFT (to be auctioned)`);
    console.log(`    Debt:             $${hre.ethers.formatEther(debtAfter)} outstanding`);

    console.log("\n═══════════════════════════════════════════");
    console.log("           GAS ANALYTICS                   ");
    console.log("═══════════════════════════════════════════\n");

    const totalGas = queueReceipt.gasUsed + liquidateReceipt.gasUsed;
    console.log(`  Queue Liquidation:  ${queueReceipt.gasUsed.toString().padStart(10)} gas`);
    console.log(`  Execute Liquidation: ${liquidateReceipt.gasUsed.toString().padStart(10)} gas`);
    console.log(`  ───────────────────────────────────────────`);
    console.log(`  TOTAL:              ${totalGas.toString().padStart(10)} gas`);

    const gasPrice = hre.ethers.parseUnits("20", "gwei");
    const totalCostWei = totalGas * gasPrice;
    const totalCostEth = hre.ethers.formatEther(totalCostWei);
    console.log(`\n  Estimated Cost (20 gwei): ${totalCostEth} ETH`);

    console.log("\n═══════════════════════════════════════════");
    console.log("           KEY TAKEAWAYS                   ");
    console.log("═══════════════════════════════════════════\n");
    console.log("  1. Liquidation only triggers when collateral < 120%");
    console.log("  2. Borrowers have 24-hour grace period to respond");
    console.log("  3. 10% liquidation penalty applied to debt");
    console.log("  4. NFT transferred to treasury for recovery");
    console.log("  5. Protocol maintains solvency through penalties");

    console.log("\n✓ LIQUIDATION SIMULATION COMPLETE\n");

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
