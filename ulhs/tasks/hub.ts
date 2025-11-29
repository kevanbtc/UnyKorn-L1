import { task } from "hardhat/config";
import { ethers } from "ethers";

/**
 * Hub Management Tasks
 * 
 * Operational commands for Liquidity Hub management:
 * - List all registered Hubs
 * - View Hub details and metrics
 * - Configure Hub asset caps and limits
 * - Manage Spoke credit lines
 * - Emergency pause/unpause operations
 */

task("hub:list", "List all registered Liquidity Hubs")
  .setAction(async (_, hre) => {
    const registry = await hre.ethers.getContract("HubRegistry");
    const hubCount = await registry.hubCount();

    console.log("\n📘 Registered Liquidity Hubs:\n");
    console.log("=".repeat(80));

    if (hubCount === 0n) {
      console.log("  No Hubs registered yet.");
      console.log("=".repeat(80));
      return;
    }

    for (let i = 0; i < Number(hubCount); i++) {
      const hubAddress = await registry.hubByIndex(i);
      const hubData = await registry.getHub(hubAddress);
      
      console.log(`${i + 1}. ${hubAddress}`);
      console.log(`   Name: ${hubData.name}`);
      console.log(`   Active: ${hubData.isActive ? "✅" : "❌"}`);
      console.log(`   Spokes: ${hubData.spokeCount}`);
      console.log();
    }

    console.log("=".repeat(80));
  });

task("hub:summary", "Show detailed Hub information and metrics")
  .addParam("hub", "Hub contract address")
  .setAction(async ({ hub }, hre) => {
    const hubContract = await hre.ethers.getContractAt("LiquidityHub", hub);
    const registry = await hre.ethers.getContract("HubRegistry");

    console.log("\n📊 Liquidity Hub Summary\n");
    console.log("=".repeat(80));

    try {
      // Hub metadata
      const hubData = await registry.getHub(hub);
      console.log(`Name: ${hubData.name}`);
      console.log(`Address: ${hub}`);
      console.log(`Active: ${hubData.isActive ? "✅" : "❌"}`);
      console.log(`Registered Spokes: ${hubData.spokeCount}`);
      console.log();

      // Total liquidity
      const totalLiquidity = await hubContract.getTotalLiquidity();
      console.log(`Total Liquidity: ${ethers.formatUnits(totalLiquidity, 6)} USDC`);

      // Available liquidity
      const availableLiquidity = await hubContract.getAvailableLiquidity();
      console.log(`Available Liquidity: ${ethers.formatUnits(availableLiquidity, 6)} USDC`);

      // Credit allocated
      const creditAllocated = await hubContract.getTotalCreditAllocated();
      console.log(`Credit Allocated: ${ethers.formatUnits(creditAllocated, 6)} USDC`);

      // Credit utilized
      const creditUtilized = await hubContract.getTotalCreditUtilized();
      console.log(`Credit Utilized: ${ethers.formatUnits(creditUtilized, 6)} USDC`);

      // Utilization rate
      const utilizationRate = totalLiquidity > 0n 
        ? (creditUtilized * 10000n) / totalLiquidity 
        : 0n;
      console.log(`Utilization Rate: ${Number(utilizationRate) / 100}%`);

    } catch (error: any) {
      console.log("⚠️  Error fetching Hub data:", error.message);
    }

    console.log("=".repeat(80));
  });

task("hub:allocate-credit", "Allocate credit line from Hub to Spoke")
  .addParam("hub", "Hub contract address")
  .addParam("spoke", "Spoke contract address")
  .addParam("amount", "Credit line amount (in USDC)")
  .setAction(async ({ hub, spoke, amount }, hre) => {
    const hubContract = await hre.ethers.getContractAt("LiquidityHub", hub);
    
    console.log("\n💰 Allocating Hub Credit Line...\n");
    console.log("=".repeat(80));
    console.log(`Hub: ${hub}`);
    console.log(`Spoke: ${spoke}`);
    console.log(`Amount: ${amount} USDC`);
    console.log("=".repeat(80));

    const amountWei = ethers.parseUnits(amount, 6); // USDC has 6 decimals
    
    const tx = await hubContract.allocateCreditToSpoke(spoke, amountWei);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Credit line allocated successfully!");
  });

task("hub:return-credit", "Return unused credit from Spoke to Hub")
  .addParam("hub", "Hub contract address")
  .addParam("spoke", "Spoke contract address")
  .addParam("amount", "Amount to return (in USDC)")
  .setAction(async ({ hub, spoke, amount }, hre) => {
    const hubContract = await hre.ethers.getContractAt("LiquidityHub", hub);
    
    console.log("\n🔄 Returning Credit to Hub...\n");
    console.log("=".repeat(80));
    console.log(`Hub: ${hub}`);
    console.log(`Spoke: ${spoke}`);
    console.log(`Amount: ${amount} USDC`);
    console.log("=".repeat(80));

    const amountWei = ethers.parseUnits(amount, 6);
    
    const tx = await hubContract.returnCreditFromSpoke(spoke, amountWei);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Credit returned successfully!");
  });

task("hub:pause", "Emergency pause Hub operations")
  .addParam("hub", "Hub contract address")
  .setAction(async ({ hub }, hre) => {
    const hubContract = await hre.ethers.getContractAt("LiquidityHub", hub);
    
    console.log("\n⏸️  Pausing Hub Operations...\n");
    console.log("=".repeat(80));
    console.log(`Hub: ${hub}`);
    console.log("=".repeat(80));

    const tx = await hubContract.pause();
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Hub paused successfully!");
    console.log("⚠️  All supply/borrow operations are now disabled.");
  });

task("hub:unpause", "Resume Hub operations after pause")
  .addParam("hub", "Hub contract address")
  .setAction(async ({ hub }, hre) => {
    const hubContract = await hre.ethers.getContractAt("LiquidityHub", hub);
    
    console.log("\n▶️  Resuming Hub Operations...\n");
    console.log("=".repeat(80));
    console.log(`Hub: ${hub}`);
    console.log("=".repeat(80));

    const tx = await hubContract.unpause();
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Hub unpaused successfully!");
    console.log("✅ Supply/borrow operations are now enabled.");
  });

task("hub:flash-loan", "Execute flash loan from Hub")
  .addParam("hub", "Hub contract address")
  .addParam("receiver", "Flash loan receiver contract address")
  .addParam("asset", "Asset address to borrow")
  .addParam("amount", "Amount to borrow")
  .addOptionalParam("params", "Additional parameters (hex encoded)", "0x")
  .setAction(async ({ hub, receiver, asset, amount, params }, hre) => {
    const hubContract = await hre.ethers.getContractAt("LiquidityHub", hub);
    
    console.log("\n⚡ Executing Flash Loan...\n");
    console.log("=".repeat(80));
    console.log(`Hub: ${hub}`);
    console.log(`Receiver: ${receiver}`);
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log("=".repeat(80));

    const amountWei = ethers.parseUnits(amount, 6);
    
    const tx = await hubContract.executeFlashLoan(receiver, asset, amountWei, params);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Flash loan executed successfully!");
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);
  });

task("hub:spokes", "List all Spokes registered to a Hub")
  .addParam("hub", "Hub contract address")
  .setAction(async ({ hub }, hre) => {
    const registry = await hre.ethers.getContract("HubRegistry");
    
    console.log("\n🗣️  Hub Spokes\n");
    console.log("=".repeat(80));

    try {
      const hubData = await registry.getHub(hub);
      const spokeCount = Number(hubData.spokeCount);

      if (spokeCount === 0) {
        console.log("  No Spokes registered to this Hub.");
        console.log("=".repeat(80));
        return;
      }

      for (let i = 0; i < spokeCount; i++) {
        const spokeAddress = await registry.getSpokeByIndex(hub, i);
        const spokeContract = await hre.ethers.getContractAt("SpokeBase", spokeAddress);
        
        const spokeName = await spokeContract.spokeName();
        const accessMode = await spokeContract.accessMode();
        const modeLabel = accessMode === 0 ? "PERMISSIONLESS" : "PERMISSIONED";
        
        console.log(`${i + 1}. ${spokeAddress}`);
        console.log(`   Name: ${spokeName}`);
        console.log(`   Mode: ${modeLabel}`);
        console.log();
      }

      console.log("=".repeat(80));
    } catch (error: any) {
      console.log("⚠️  Error fetching Spoke data:", error.message);
      console.log("=".repeat(80));
    }
  });
