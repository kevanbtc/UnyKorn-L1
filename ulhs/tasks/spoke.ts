import { task } from "hardhat/config";
import { ethers } from "ethers";

/**
 * Spoke Management Tasks
 * 
 * Operational commands for Spoke (client borrowing engine) management:
 * - List all registered Spokes
 * - View Spoke details and configuration
 * - Check access mode (PERMISSIONED vs PERMISSIONLESS)
 * - View user positions and health factors
 * - Manage liquidation thresholds
 */

task("spoke:list", "List all registered Spokes")
  .setAction(async (_, hre) => {
    const registry = await hre.ethers.getContract("HubRegistry");
    const hubCount = await registry.hubCount();

    console.log("\n🗣️  Registered Spokes\n");
    console.log("=".repeat(80));

    let totalSpokes = 0;

    for (let i = 0; i < Number(hubCount); i++) {
      const hubAddress = await registry.hubByIndex(i);
      const hubData = await registry.getHub(hubAddress);
      const spokeCount = Number(hubData.spokeCount);

      if (spokeCount > 0) {
        console.log(`\nHub: ${hubAddress} (${hubData.name})`);
        console.log("-".repeat(80));

        for (let j = 0; j < spokeCount; j++) {
          const spokeAddress = await registry.getSpokeByIndex(hubAddress, j);
          const spokeContract = await hre.ethers.getContractAt("SpokeBase", spokeAddress);
          
          try {
            const spokeName = await spokeContract.spokeName();
            const accessMode = await spokeContract.accessMode();
            const modeLabel = accessMode === 0 ? "🌐 PERMISSIONLESS" : "🔒 PERMISSIONED";
            
            totalSpokes++;
            console.log(`  ${totalSpokes}. ${spokeAddress}`);
            console.log(`     Name: ${spokeName}`);
            console.log(`     Mode: ${modeLabel}`);
          } catch (error: any) {
            console.log(`  ${totalSpokes}. ${spokeAddress} (error reading data)`);
          }
        }
      }
    }

    if (totalSpokes === 0) {
      console.log("  No Spokes registered yet.");
    }

    console.log("\n" + "=".repeat(80));
  });

task("spoke:summary", "Show detailed Spoke information")
  .addParam("spoke", "Spoke contract address")
  .setAction(async ({ spoke }, hre) => {
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);

    console.log("\n📊 Spoke Summary\n");
    console.log("=".repeat(80));

    try {
      // Basic info
      const spokeName = await spokeContract.spokeName();
      const spokeDomain = await spokeContract.spokeDomain();
      const accessMode = await spokeContract.accessMode();
      const modeLabel = accessMode === 0 ? "🌐 PERMISSIONLESS" : "🔒 PERMISSIONED";

      console.log(`Name: ${spokeName}`);
      console.log(`Domain: ${spokeDomain}`);
      console.log(`Address: ${spoke}`);
      console.log(`Access Mode: ${modeLabel}`);
      console.log();

      // Configuration
      const spokeConfig = await spokeContract.getSpokeConfig();
      console.log("Configuration:");
      console.log(`  Liquidation Threshold: ${Number(spokeConfig.liquidationThreshold) / 100}%`);
      console.log(`  Liquidation Bonus: ${Number(spokeConfig.liquidationBonus) / 100}%`);
      console.log(`  Max Reserves: ${spokeConfig.maxReserves}`);
      console.log();

      // Credit line info
      const creditLine = await spokeContract.getCreditLine();
      console.log("Credit Line:");
      console.log(`  Limit: ${ethers.formatUnits(creditLine.limit, 6)} USDC`);
      console.log(`  Utilized: ${ethers.formatUnits(creditLine.utilized, 6)} USDC`);
      console.log(`  Available: ${ethers.formatUnits(creditLine.limit - creditLine.utilized, 6)} USDC`);
      
      const utilizationRate = creditLine.limit > 0n 
        ? (creditLine.utilized * 10000n) / creditLine.limit 
        : 0n;
      console.log(`  Utilization: ${Number(utilizationRate) / 100}%`);
      console.log();

      // Reserve count
      const reserveCount = await spokeContract.getReserveCount();
      console.log(`Active Reserves: ${reserveCount}`);

    } catch (error: any) {
      console.log("⚠️  Error fetching Spoke data:", error.message);
    }

    console.log("=".repeat(80));
  });

task("spoke:reserves", "List all reserves in a Spoke")
  .addParam("spoke", "Spoke contract address")
  .setAction(async ({ spoke }, hre) => {
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);

    console.log("\n🏦 Spoke Reserves\n");
    console.log("=".repeat(80));

    try {
      const reserveCount = await spokeContract.getReserveCount();

      if (reserveCount === 0n) {
        console.log("  No reserves configured yet.");
        console.log("=".repeat(80));
        return;
      }

      for (let i = 0; i < Number(reserveCount); i++) {
        const reserveId = await spokeContract.getReserveByIndex(i);
        const reserveData = await spokeContract.getReserve(reserveId);
        
        console.log(`${i + 1}. Reserve ID: ${reserveId}`);
        console.log(`   Asset: ${reserveData.asset}`);
        console.log(`   Total Supplied: ${ethers.formatUnits(reserveData.totalSupplied, 6)}`);
        console.log(`   Total Borrowed: ${ethers.formatUnits(reserveData.totalBorrowed, 6)}`);
        console.log(`   Supply APY: ${Number(reserveData.supplyAPY) / 100}%`);
        console.log(`   Borrow APY: ${Number(reserveData.borrowAPY) / 100}%`);
        console.log(`   Active: ${reserveData.isActive ? "✅" : "❌"}`);
        console.log();
      }

      console.log("=".repeat(80));
    } catch (error: any) {
      console.log("⚠️  Error fetching reserve data:", error.message);
      console.log("=".repeat(80));
    }
  });

task("spoke:user-position", "View user's position in a Spoke")
  .addParam("spoke", "Spoke contract address")
  .addParam("user", "User address")
  .setAction(async ({ spoke, user }, hre) => {
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);

    console.log("\n👤 User Position\n");
    console.log("=".repeat(80));
    console.log(`Spoke: ${spoke}`);
    console.log(`User: ${user}`);
    console.log("=".repeat(80));

    try {
      // Account data
      const accountData = await spokeContract.getUserAccountData(user);
      
      console.log("\nAccount Summary:");
      console.log(`  Total Collateral: ${ethers.formatUnits(accountData.totalCollateral, 6)} USDC`);
      console.log(`  Total Debt: ${ethers.formatUnits(accountData.totalDebt, 6)} USDC`);
      console.log(`  Available Borrow: ${ethers.formatUnits(accountData.availableBorrow, 6)} USDC`);
      console.log(`  Liquidation Threshold: ${Number(accountData.liquidationThreshold) / 100}%`);
      console.log();

      // Health factor
      const healthFactor = await spokeContract.getHealthFactor(user);
      const healthColor = healthFactor >= 15000n ? "✅" : healthFactor >= 10000n ? "⚠️" : "🚨";
      console.log(`Health Factor: ${healthColor} ${ethers.formatUnits(healthFactor, 4)}`);
      
      if (healthFactor < 10000n) {
        console.log("⚠️  WARNING: User is at risk of liquidation!");
      }

    } catch (error: any) {
      console.log("⚠️  Error fetching user position:", error.message);
    }

    console.log("=".repeat(80));
  });

task("spoke:pause", "Emergency pause Spoke operations")
  .addParam("spoke", "Spoke contract address")
  .setAction(async ({ spoke }, hre) => {
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);
    
    console.log("\n⏸️  Pausing Spoke Operations...\n");
    console.log("=".repeat(80));
    console.log(`Spoke: ${spoke}`);
    console.log("=".repeat(80));

    const tx = await spokeContract.pause();
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Spoke paused successfully!");
    console.log("⚠️  All supply/borrow operations are now disabled.");
  });

task("spoke:unpause", "Resume Spoke operations after pause")
  .addParam("spoke", "Spoke contract address")
  .setAction(async ({ spoke }, hre) => {
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);
    
    console.log("\n▶️  Resuming Spoke Operations...\n");
    console.log("=".repeat(80));
    console.log(`Spoke: ${spoke}`);
    console.log("=".repeat(80));

    const tx = await spokeContract.unpause();
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Spoke unpaused successfully!");
    console.log("✅ Supply/borrow operations are now enabled.");
  });

task("spoke:update-liquidation-threshold", "Update Spoke liquidation threshold")
  .addParam("spoke", "Spoke contract address")
  .addParam("threshold", "New liquidation threshold (basis points, e.g., 8000 = 80%)")
  .setAction(async ({ spoke, threshold }, hre) => {
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);
    
    console.log("\n⚙️  Updating Liquidation Threshold...\n");
    console.log("=".repeat(80));
    console.log(`Spoke: ${spoke}`);
    console.log(`New Threshold: ${Number(threshold) / 100}%`);
    console.log("=".repeat(80));

    const tx = await spokeContract.updateLiquidationThreshold(threshold);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Liquidation threshold updated successfully!");
  });

task("spoke:update-liquidation-bonus", "Update Spoke liquidation bonus")
  .addParam("spoke", "Spoke contract address")
  .addParam("bonus", "New liquidation bonus (basis points, e.g., 10500 = 5% bonus)")
  .setAction(async ({ spoke, bonus }, hre) => {
    const spokeContract = await hre.ethers.getContractAt("SpokeBase", spoke);
    
    console.log("\n⚙️  Updating Liquidation Bonus...\n");
    console.log("=".repeat(80));
    console.log(`Spoke: ${spoke}`);
    console.log(`New Bonus: ${(Number(bonus) - 10000) / 100}%`);
    console.log("=".repeat(80));

    const tx = await spokeContract.updateLiquidationBonus(bonus);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Liquidation bonus updated successfully!");
  });
