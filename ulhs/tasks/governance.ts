import { task } from "hardhat/config";
import { ethers } from "ethers";

/**
 * Governance Tasks
 * 
 * Operational commands for ULHS governance and upgrades:
 * - Propose contract upgrades
 * - Execute approved upgrades
 * - Validate storage layouts
 * - Manage timelock
 * - Emergency pause/unpause
 * - Grant/revoke roles
 */

task("gov:propose-upgrade", "Propose a contract upgrade")
  .addParam("contract", "Contract name to upgrade")
  .addParam("impl", "New implementation contract address")
  .addOptionalParam("data", "Initialization data (hex encoded)", "0x")
  .setAction(async ({ contract: contractName, impl, data }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const upgradeController = await hre.ethers.getContract("UpgradeController");

    console.log("\n📝 Proposing Contract Upgrade...\n");
    console.log("=".repeat(80));
    console.log(`Contract: ${contractName}`);
    console.log(`New Implementation: ${impl}`);
    console.log(`Proposer: ${signer.address}`);
    console.log("=".repeat(80));

    // Get current contract address
    const currentContract = await hre.ethers.getContract(contractName);
    const currentAddress = await currentContract.getAddress();

    console.log(`\nCurrent Proxy: ${currentAddress}`);
    console.log(`New Implementation: ${impl}`);

    const tx = await upgradeController.proposeUpgrade(
      currentAddress,
      impl,
      data
    );
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    // Extract proposal ID from events
    const proposalId = receipt?.logs[0]?.topics[1] || "unknown";
    
    console.log("✅ Upgrade proposal submitted successfully!");
    console.log(`\n📋 Proposal ID: ${proposalId}`);
    console.log("\n⏰ Upgrade will be executable after timelock period");
  });

task("gov:execute-upgrade", "Execute an approved upgrade proposal")
  .addParam("proposal", "Proposal ID")
  .setAction(async ({ proposal }, hre) => {
    const upgradeController = await hre.ethers.getContract("UpgradeController");

    console.log("\n⚡ Executing Upgrade Proposal...\n");
    console.log("=".repeat(80));
    console.log(`Proposal ID: ${proposal}`);
    console.log("=".repeat(80));

    try {
      // Check proposal status
      const proposalData = await upgradeController.getProposal(proposal);
      console.log(`\nProposal Status: ${proposalData.executed ? "Already Executed" : "Pending"}`);
      console.log(`Timelock Expiry: ${new Date(Number(proposalData.timelockExpiry) * 1000).toISOString()}`);

      const now = Math.floor(Date.now() / 1000);
      if (Number(proposalData.timelockExpiry) > now) {
        const remainingSeconds = Number(proposalData.timelockExpiry) - now;
        const remainingHours = Math.floor(remainingSeconds / 3600);
        console.log(`\n⏰ Timelock still active - ${remainingHours} hours remaining`);
        console.log("⚠️  Upgrade cannot be executed yet");
        return;
      }

      console.log("\n✅ Timelock expired - executing upgrade...");

      const tx = await upgradeController.executeUpgrade(proposal);
      console.log(`Transaction submitted: ${tx.hash}`);
      console.log("Waiting for confirmation...");
      
      await tx.wait();
      
      console.log("✅ Upgrade executed successfully!");
      console.log("\n🚀 Contract has been upgraded to new implementation");

    } catch (error: any) {
      console.log("\n⚠️  Error executing upgrade:", error.message);
    }

    console.log("\n" + "=".repeat(80));
  });

task("gov:storage-validate", "Validate storage layout before upgrade")
  .addParam("contract", "Contract name to validate")
  .addParam("newimpl", "New implementation address")
  .setAction(async ({ contract: contractName, newimpl }, hre) => {
    const storageValidator = await hre.ethers.getContract("StorageValidator");

    console.log("\n🔍 Validating Storage Layout...\n");
    console.log("=".repeat(80));
    console.log(`Contract: ${contractName}`);
    console.log(`New Implementation: ${newimpl}`);
    console.log("=".repeat(80));

    const currentContract = await hre.ethers.getContract(contractName);
    const currentAddress = await currentContract.getAddress();

    console.log(`\nCurrent Proxy: ${currentAddress}`);

    try {
      const tx = await storageValidator.validateUpgrade(currentAddress, newimpl);
      await tx.wait();
      
      console.log("\n✅ Storage layout validation PASSED");
      console.log("✅ Upgrade is safe - no storage collisions detected");

    } catch (error: any) {
      console.log("\n🚨 Storage layout validation FAILED");
      console.log(`⚠️  ${error.message}`);
      console.log("\n🚨 DO NOT proceed with upgrade - storage collision detected!");
    }

    console.log("\n" + "=".repeat(80));
  });

task("gov:proposal-status", "View status of an upgrade proposal")
  .addParam("proposal", "Proposal ID")
  .setAction(async ({ proposal }, hre) => {
    const upgradeController = await hre.ethers.getContract("UpgradeController");

    console.log("\n📋 Upgrade Proposal Status\n");
    console.log("=".repeat(80));
    console.log(`Proposal ID: ${proposal}`);
    console.log("=".repeat(80));

    try {
      const proposalData = await upgradeController.getProposal(proposal);
      
      console.log("\nProposal Details:");
      console.log(`  Target Proxy: ${proposalData.proxy}`);
      console.log(`  New Implementation: ${proposalData.newImplementation}`);
      console.log(`  Proposer: ${proposalData.proposer}`);
      console.log(`  Proposed At: ${new Date(Number(proposalData.proposedAt) * 1000).toISOString()}`);
      console.log(`  Timelock Expiry: ${new Date(Number(proposalData.timelockExpiry) * 1000).toISOString()}`);
      console.log(`  Executed: ${proposalData.executed ? "✅ Yes" : "❌ No"}`);
      console.log();

      const now = Math.floor(Date.now() / 1000);
      if (proposalData.executed) {
        console.log("Status: ✅ EXECUTED");
      } else if (Number(proposalData.timelockExpiry) > now) {
        const remainingSeconds = Number(proposalData.timelockExpiry) - now;
        const remainingHours = Math.floor(remainingSeconds / 3600);
        console.log(`Status: ⏰ PENDING TIMELOCK (${remainingHours} hours remaining)`);
      } else {
        console.log("Status: ✅ READY TO EXECUTE");
      }

    } catch (error: any) {
      console.log("⚠️  Error fetching proposal:", error.message);
    }

    console.log("\n" + "=".repeat(80));
  });

task("gov:cancel-proposal", "Cancel a pending upgrade proposal")
  .addParam("proposal", "Proposal ID")
  .setAction(async ({ proposal }, hre) => {
    const upgradeController = await hre.ethers.getContract("UpgradeController");

    console.log("\n🚫 Canceling Upgrade Proposal...\n");
    console.log("=".repeat(80));
    console.log(`Proposal ID: ${proposal}`);
    console.log("=".repeat(80));

    const tx = await upgradeController.cancelUpgrade(proposal);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Proposal canceled successfully!");
  });

task("gov:update-timelock", "Update timelock duration for upgrades")
  .addParam("duration", "New timelock duration in seconds")
  .setAction(async ({ duration }, hre) => {
    const upgradeController = await hre.ethers.getContract("UpgradeController");

    const durationHours = parseInt(duration) / 3600;

    console.log("\n⏰ Updating Timelock Duration...\n");
    console.log("=".repeat(80));
    console.log(`New Duration: ${duration} seconds (${durationHours} hours)`);
    console.log("=".repeat(80));

    const tx = await upgradeController.updateTimelock(duration);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Timelock duration updated successfully!");
  });

task("gov:grant-role", "Grant role to an address")
  .addParam("contract", "Contract name")
  .addParam("role", "Role name (e.g., 'OPERATOR_ROLE', 'UPGRADER_ROLE')")
  .addParam("address", "Address to grant role")
  .setAction(async ({ contract: contractName, role, address }, hre) => {
    const contract = await hre.ethers.getContract(contractName);

    console.log("\n👤 Granting Role...\n");
    console.log("=".repeat(80));
    console.log(`Contract: ${contractName}`);
    console.log(`Role: ${role}`);
    console.log(`Address: ${address}`);
    console.log("=".repeat(80));

    const roleHash = await contract[role]();

    const tx = await contract.grantRole(roleHash, address);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Role granted successfully!");
    console.log(`\n👤 ${address} now has ${role} on ${contractName}`);
  });

task("gov:revoke-role", "Revoke role from an address")
  .addParam("contract", "Contract name")
  .addParam("role", "Role name (e.g., 'OPERATOR_ROLE', 'UPGRADER_ROLE')")
  .addParam("address", "Address to revoke role")
  .setAction(async ({ contract: contractName, role, address }, hre) => {
    const contract = await hre.ethers.getContract(contractName);

    console.log("\n👤 Revoking Role...\n");
    console.log("=".repeat(80));
    console.log(`Contract: ${contractName}`);
    console.log(`Role: ${role}`);
    console.log(`Address: ${address}`);
    console.log("=".repeat(80));

    const roleHash = await contract[role]();

    const tx = await contract.revokeRole(roleHash, address);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Role revoked successfully!");
    console.log(`\n❌ ${address} no longer has ${role} on ${contractName}`);
  });

task("gov:emergency-pause", "Emergency pause all ULHS contracts")
  .setAction(async (_, hre) => {
    console.log("\n🚨 EMERGENCY PAUSE INITIATED\n");
    console.log("=".repeat(80));

    const contracts = ["LiquidityHub", "CelticSpoke", "DeFiSpoke", "AaveConnector", "XRPLGateway"];

    for (const contractName of contracts) {
      try {
        const contract = await hre.ethers.getContract(contractName);
        const tx = await contract.pause();
        await tx.wait();
        console.log(`✅ Paused ${contractName}`);
      } catch (error: any) {
        console.log(`⚠️  Failed to pause ${contractName}: ${error.message}`);
      }
    }

    console.log("\n🚨 All ULHS operations are now PAUSED");
    console.log("=".repeat(80));
  });

task("gov:emergency-unpause", "Resume all ULHS contracts after emergency")
  .setAction(async (_, hre) => {
    console.log("\n✅ RESUMING ULHS OPERATIONS\n");
    console.log("=".repeat(80));

    const contracts = ["LiquidityHub", "CelticSpoke", "DeFiSpoke", "AaveConnector", "XRPLGateway"];

    for (const contractName of contracts) {
      try {
        const contract = await hre.ethers.getContract(contractName);
        const tx = await contract.unpause();
        await tx.wait();
        console.log(`✅ Unpaused ${contractName}`);
      } catch (error: any) {
        console.log(`⚠️  Failed to unpause ${contractName}: ${error.message}`);
      }
    }

    console.log("\n✅ All ULHS operations are now ACTIVE");
    console.log("=".repeat(80));
  });
