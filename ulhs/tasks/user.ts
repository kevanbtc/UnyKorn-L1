import { task } from "hardhat/config";
import { ethers } from "ethers";

/**
 * User Action Tasks
 * 
 * End-user operational commands for interacting with Spokes:
 * - Supply collateral
 * - Borrow assets
 * - Repay debt
 * - Withdraw collateral
 * - Check account status
 * - Liquidate undercollateralized positions
 */

task("user:supply", "Supply collateral to a Spoke")
  .addParam("spoke", "Spoke contract address")
  .addParam("asset", "Asset address to supply")
  .addParam("amount", "Amount to supply")
  .addOptionalParam("onbehalf", "Supply on behalf of another address (optional)")
  .setAction(async ({ spoke, asset, amount, onbehalf }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);
    const assetContract = await hre.ethers.getContractAt("IERC20", asset);

    console.log("\n💰 Supplying Collateral...\n");
    console.log("=".repeat(80));
    console.log(`Spoke: ${spoke}`);
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log(`Supplier: ${signer.address}`);
    if (onbehalf) {
      console.log(`On Behalf Of: ${onbehalf}`);
    }
    console.log("=".repeat(80));

    const amountWei = ethers.parseUnits(amount, 6); // Assuming 6 decimals for USDC

    // Check allowance
    const allowance = await assetContract.allowance(signer.address, spoke);
    if (allowance < amountWei) {
      console.log("\n📝 Approving asset transfer...");
      const approveTx = await assetContract.approve(spoke, amountWei);
      await approveTx.wait();
      console.log("✅ Approval confirmed");
    }

    // Supply
    console.log("\n📥 Executing supply...");
    const recipient = onbehalf || signer.address;
    const tx = await spokeContract.supply(asset, amountWei, recipient);
    console.log(`Transaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Supply successful!");
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);
  });

task("user:borrow", "Borrow assets from a Spoke")
  .addParam("spoke", "Spoke contract address")
  .addParam("asset", "Asset address to borrow")
  .addParam("amount", "Amount to borrow")
  .addOptionalParam("onbehalf", "Borrow on behalf of another address (optional)")
  .setAction(async ({ spoke, asset, amount, onbehalf }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);

    console.log("\n💸 Borrowing Assets...\n");
    console.log("=".repeat(80));
    console.log(`Spoke: ${spoke}`);
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log(`Borrower: ${signer.address}`);
    if (onbehalf) {
      console.log(`On Behalf Of: ${onbehalf}`);
    }
    console.log("=".repeat(80));

    const amountWei = ethers.parseUnits(amount, 6);

    // Check health factor before borrowing
    const userAddress = onbehalf || signer.address;
    const healthFactorBefore = await spokeContract.getHealthFactor(userAddress);
    console.log(`\nCurrent Health Factor: ${ethers.formatUnits(healthFactorBefore, 4)}`);

    console.log("\n📤 Executing borrow...");
    const tx = await spokeContract.borrow(asset, amountWei, userAddress);
    console.log(`Transaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Borrow successful!");
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);

    // Check health factor after borrowing
    const healthFactorAfter = await spokeContract.getHealthFactor(userAddress);
    console.log(`\nNew Health Factor: ${ethers.formatUnits(healthFactorAfter, 4)}`);
    
    if (healthFactorAfter < 12000n) {
      console.log("⚠️  WARNING: Health factor is low. Consider adding more collateral.");
    }
  });

task("user:repay", "Repay borrowed assets to a Spoke")
  .addParam("spoke", "Spoke contract address")
  .addParam("asset", "Asset address to repay")
  .addParam("amount", "Amount to repay (use 'max' for full repayment)")
  .addOptionalParam("onbehalf", "Repay on behalf of another address (optional)")
  .setAction(async ({ spoke, asset, amount, onbehalf }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);
    const assetContract = await hre.ethers.getContractAt("IERC20", asset);

    console.log("\n💵 Repaying Debt...\n");
    console.log("=".repeat(80));
    console.log(`Spoke: ${spoke}`);
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log(`Repayer: ${signer.address}`);
    if (onbehalf) {
      console.log(`On Behalf Of: ${onbehalf}`);
    }
    console.log("=".repeat(80));

    const userAddress = onbehalf || signer.address;

    // Determine amount (handle 'max' case)
    let amountWei: bigint;
    if (amount.toLowerCase() === "max") {
      const accountData = await spokeContract.getUserAccountData(userAddress);
      amountWei = accountData.totalDebt;
      console.log(`\nRepaying full debt: ${ethers.formatUnits(amountWei, 6)}`);
    } else {
      amountWei = ethers.parseUnits(amount, 6);
    }

    // Check allowance
    const allowance = await assetContract.allowance(signer.address, spoke);
    if (allowance < amountWei) {
      console.log("\n📝 Approving asset transfer...");
      const approveTx = await assetContract.approve(spoke, amountWei);
      await approveTx.wait();
      console.log("✅ Approval confirmed");
    }

    // Repay
    console.log("\n📥 Executing repayment...");
    const tx = await spokeContract.repay(asset, amountWei, userAddress);
    console.log(`Transaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Repayment successful!");
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);

    // Check health factor after repayment
    const healthFactorAfter = await spokeContract.getHealthFactor(userAddress);
    console.log(`\nNew Health Factor: ${ethers.formatUnits(healthFactorAfter, 4)}`);
  });

task("user:withdraw", "Withdraw collateral from a Spoke")
  .addParam("spoke", "Spoke contract address")
  .addParam("asset", "Asset address to withdraw")
  .addParam("amount", "Amount to withdraw (use 'max' for full withdrawal)")
  .addOptionalParam("to", "Recipient address (optional, defaults to signer)")
  .setAction(async ({ spoke, asset, amount, to }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);

    console.log("\n💵 Withdrawing Collateral...\n");
    console.log("=".repeat(80));
    console.log(`Spoke: ${spoke}`);
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log(`Withdrawer: ${signer.address}`);
    if (to) {
      console.log(`Recipient: ${to}`);
    }
    console.log("=".repeat(80));

    // Determine amount (handle 'max' case)
    let amountWei: bigint;
    if (amount.toLowerCase() === "max") {
      const accountData = await spokeContract.getUserAccountData(signer.address);
      amountWei = accountData.totalCollateral;
      console.log(`\nWithdrawing full collateral: ${ethers.formatUnits(amountWei, 6)}`);
    } else {
      amountWei = ethers.parseUnits(amount, 6);
    }

    // Check health factor before withdrawal
    const healthFactorBefore = await spokeContract.getHealthFactor(signer.address);
    console.log(`\nCurrent Health Factor: ${ethers.formatUnits(healthFactorBefore, 4)}`);

    console.log("\n📤 Executing withdrawal...");
    const recipient = to || signer.address;
    const tx = await spokeContract.withdraw(asset, amountWei, recipient);
    console.log(`Transaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Withdrawal successful!");
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);

    // Check health factor after withdrawal
    const healthFactorAfter = await spokeContract.getHealthFactor(signer.address);
    console.log(`\nNew Health Factor: ${ethers.formatUnits(healthFactorAfter, 4)}`);
    
    if (healthFactorAfter < 12000n) {
      console.log("⚠️  WARNING: Health factor is low after withdrawal.");
    }
  });

task("user:account", "View user account summary")
  .addParam("spoke", "Spoke contract address")
  .addParam("user", "User address")
  .setAction(async ({ spoke, user }, hre) => {
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);

    console.log("\n👤 User Account Summary\n");
    console.log("=".repeat(80));
    console.log(`Spoke: ${spoke}`);
    console.log(`User: ${user}`);
    console.log("=".repeat(80));

    try {
      const accountData = await spokeContract.getUserAccountData(user);
      
      console.log("\n💰 Account Balances:");
      console.log(`  Total Collateral: ${ethers.formatUnits(accountData.totalCollateral, 6)} USDC`);
      console.log(`  Total Debt: ${ethers.formatUnits(accountData.totalDebt, 6)} USDC`);
      console.log(`  Available to Borrow: ${ethers.formatUnits(accountData.availableBorrow, 6)} USDC`);
      console.log();

      const healthFactor = await spokeContract.getHealthFactor(user);
      const healthColor = healthFactor >= 15000n ? "✅ HEALTHY" : 
                          healthFactor >= 10000n ? "⚠️  AT RISK" : 
                          "🚨 LIQUIDATABLE";
      
      console.log("📊 Health Metrics:");
      console.log(`  Health Factor: ${healthColor} (${ethers.formatUnits(healthFactor, 4)})`);
      console.log(`  Liquidation Threshold: ${Number(accountData.liquidationThreshold) / 100}%`);
      console.log();

      if (healthFactor < 10000n) {
        console.log("🚨 CRITICAL WARNING: User is below liquidation threshold!");
        console.log("   Position can be liquidated at any time.");
      } else if (healthFactor < 12000n) {
        console.log("⚠️  WARNING: Health factor is low.");
        console.log("   Consider adding more collateral or repaying debt.");
      }

    } catch (error: any) {
      console.log("⚠️  Error fetching account data:", error.message);
    }

    console.log("=".repeat(80));
  });

task("user:liquidate", "Liquidate an undercollateralized position")
  .addParam("spoke", "Spoke contract address")
  .addParam("user", "User address to liquidate")
  .addParam("collateral", "Collateral asset address")
  .addParam("debt", "Debt asset address")
  .addParam("amount", "Debt amount to repay")
  .setAction(async ({ spoke, user, collateral, debt, amount }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);
    const debtContract = await hre.ethers.getContractAt("IERC20", debt);

    console.log("\n⚡ Liquidating Position...\n");
    console.log("=".repeat(80));
    console.log(`Spoke: ${spoke}`);
    console.log(`User: ${user}`);
    console.log(`Collateral Asset: ${collateral}`);
    console.log(`Debt Asset: ${debt}`);
    console.log(`Debt to Repay: ${amount}`);
    console.log(`Liquidator: ${signer.address}`);
    console.log("=".repeat(80));

    const amountWei = ethers.parseUnits(amount, 6);

    // Check if position is liquidatable
    const healthFactor = await spokeContract.getHealthFactor(user);
    console.log(`\nTarget Health Factor: ${ethers.formatUnits(healthFactor, 4)}`);
    
    if (healthFactor >= 10000n) {
      console.log("⚠️  Position is NOT liquidatable (health factor >= 1.0)");
      return;
    }

    // Check allowance
    const allowance = await debtContract.allowance(signer.address, spoke);
    if (allowance < amountWei) {
      console.log("\n📝 Approving debt asset transfer...");
      const approveTx = await debtContract.approve(spoke, amountWei);
      await approveTx.wait();
      console.log("✅ Approval confirmed");
    }

    // Liquidate
    console.log("\n⚡ Executing liquidation...");
    const tx = await spokeContract.liquidate(user, collateral, debt, amountWei);
    console.log(`Transaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Liquidation successful!");
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);
    console.log("\n💰 Liquidation bonus has been credited to your account.");
  });
