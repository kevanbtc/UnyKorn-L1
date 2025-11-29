import { task } from "hardhat/config";
import { ethers } from "ethers";

/**
 * Compliance Tasks
 * 
 * Operational commands for KYC/AML compliance management:
 * - Add/remove KYC-approved users
 * - Grant/revoke supply permissions
 * - Grant/revoke borrow permissions
 * - View user compliance status
 * - Manage compliance officer roles
 */

task("compliance:add-user", "Add KYC-approved user to whitelist")
  .addParam("user", "User address to whitelist")
  .addOptionalParam("supply", "Grant supply permission (true/false)", "true")
  .addOptionalParam("borrow", "Grant borrow permission (true/false)", "true")
  .setAction(async ({ user, supply, borrow }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const complianceRegistry = await hre.ethers.getContract("ComplianceRegistry");

    const canSupply = supply === "true";
    const canBorrow = borrow === "true";

    console.log("\n✅ Adding KYC-Approved User...\n");
    console.log("=".repeat(80));
    console.log(`User: ${user}`);
    console.log(`Supply Permission: ${canSupply ? "✅ Granted" : "❌ Denied"}`);
    console.log(`Borrow Permission: ${canBorrow ? "✅ Granted" : "❌ Denied"}`);
    console.log(`Compliance Officer: ${signer.address}`);
    console.log("=".repeat(80));

    const tx = await complianceRegistry.addUser(user, canSupply, canBorrow);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ User added to KYC whitelist successfully!");
    console.log(`\n👤 ${user} can now interact with PERMISSIONED Spokes`);
  });

task("compliance:remove-user", "Remove user from KYC whitelist")
  .addParam("user", "User address to remove")
  .setAction(async ({ user }, hre) => {
    const complianceRegistry = await hre.ethers.getContract("ComplianceRegistry");

    console.log("\n❌ Removing User from Whitelist...\n");
    console.log("=".repeat(80));
    console.log(`User: ${user}`);
    console.log("=".repeat(80));

    const tx = await complianceRegistry.removeUser(user);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ User removed from KYC whitelist successfully!");
    console.log(`\n❌ ${user} can no longer access PERMISSIONED Spokes`);
  });

task("compliance:grant-supply", "Grant supply permission to a user")
  .addParam("user", "User address")
  .setAction(async ({ user }, hre) => {
    const complianceRegistry = await hre.ethers.getContract("ComplianceRegistry");

    console.log("\n✅ Granting Supply Permission...\n");
    console.log("=".repeat(80));
    console.log(`User: ${user}`);
    console.log("=".repeat(80));

    const tx = await complianceRegistry.grantSupplyPermission(user);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Supply permission granted!");
    console.log(`\n👤 ${user} can now supply collateral to PERMISSIONED Spokes`);
  });

task("compliance:revoke-supply", "Revoke supply permission from a user")
  .addParam("user", "User address")
  .setAction(async ({ user }, hre) => {
    const complianceRegistry = await hre.ethers.getContract("ComplianceRegistry");

    console.log("\n❌ Revoking Supply Permission...\n");
    console.log("=".repeat(80));
    console.log(`User: ${user}`);
    console.log("=".repeat(80));

    const tx = await complianceRegistry.revokeSupplyPermission(user);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Supply permission revoked!");
    console.log(`\n❌ ${user} can no longer supply to PERMISSIONED Spokes`);
  });

task("compliance:grant-borrow", "Grant borrow permission to a user")
  .addParam("user", "User address")
  .setAction(async ({ user }, hre) => {
    const complianceRegistry = await hre.ethers.getContract("ComplianceRegistry");

    console.log("\n✅ Granting Borrow Permission...\n");
    console.log("=".repeat(80));
    console.log(`User: ${user}`);
    console.log("=".repeat(80));

    const tx = await complianceRegistry.grantBorrowPermission(user);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Borrow permission granted!");
    console.log(`\n👤 ${user} can now borrow from PERMISSIONED Spokes`);
  });

task("compliance:revoke-borrow", "Revoke borrow permission from a user")
  .addParam("user", "User address")
  .setAction(async ({ user }, hre) => {
    const complianceRegistry = await hre.ethers.getContract("ComplianceRegistry");

    console.log("\n❌ Revoking Borrow Permission...\n");
    console.log("=".repeat(80));
    console.log(`User: ${user}`);
    console.log("=".repeat(80));

    const tx = await complianceRegistry.revokeBorrowPermission(user);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Borrow permission revoked!");
    console.log(`\n❌ ${user} can no longer borrow from PERMISSIONED Spokes`);
  });

task("compliance:status", "View user's compliance status")
  .addParam("user", "User address")
  .setAction(async ({ user }, hre) => {
    const complianceRegistry = await hre.ethers.getContract("ComplianceRegistry");

    console.log("\n👤 User Compliance Status\n");
    console.log("=".repeat(80));
    console.log(`User: ${user}`);
    console.log("=".repeat(80));

    try {
      const isWhitelisted = await complianceRegistry.isWhitelisted(user);
      const canSupply = await complianceRegistry.canSupply(user);
      const canBorrow = await complianceRegistry.canBorrow(user);

      console.log("\nCompliance Status:");
      console.log(`  KYC Approved: ${isWhitelisted ? "✅ Yes" : "❌ No"}`);
      console.log(`  Supply Permission: ${canSupply ? "✅ Granted" : "❌ Denied"}`);
      console.log(`  Borrow Permission: ${canBorrow ? "✅ Granted" : "❌ Denied"}`);
      console.log();

      if (isWhitelisted) {
        console.log("✅ User can access PERMISSIONED Spokes");
        
        if (canSupply && canBorrow) {
          console.log("✅ Full access: Can supply and borrow");
        } else if (canSupply) {
          console.log("⚠️  Limited access: Can supply only");
        } else if (canBorrow) {
          console.log("⚠️  Limited access: Can borrow only");
        } else {
          console.log("⚠️  Limited access: Whitelisted but no permissions");
        }
      } else {
        console.log("❌ User CANNOT access PERMISSIONED Spokes");
        console.log("💡 User can still access PERMISSIONLESS Spokes");
      }

    } catch (error: any) {
      console.log("⚠️  Error fetching compliance status:", error.message);
    }

    console.log("\n" + "=".repeat(80));
  });

task("compliance:list-users", "List all KYC-approved users")
  .addOptionalParam("limit", "Maximum number of users to show", "20")
  .setAction(async ({ limit }, hre) => {
    const complianceRegistry = await hre.ethers.getContract("ComplianceRegistry");

    console.log("\n👥 KYC-Approved Users\n");
    console.log("=".repeat(80));

    try {
      const userCount = await complianceRegistry.getUserCount();
      const maxUsers = Math.min(Number(userCount), parseInt(limit));

      if (userCount === 0n) {
        console.log("  No users whitelisted yet.");
        console.log("=".repeat(80));
        return;
      }

      console.log(`Showing ${maxUsers} of ${userCount} total users:\n`);

      for (let i = 0; i < maxUsers; i++) {
        const userAddress = await complianceRegistry.getUserByIndex(i);
        const canSupply = await complianceRegistry.canSupply(userAddress);
        const canBorrow = await complianceRegistry.canBorrow(userAddress);
        
        const permissions = [];
        if (canSupply) permissions.push("Supply");
        if (canBorrow) permissions.push("Borrow");
        
        console.log(`${i + 1}. ${userAddress}`);
        console.log(`   Permissions: ${permissions.join(", ") || "None"}`);
      }

      console.log("\n" + "=".repeat(80));

    } catch (error: any) {
      console.log("⚠️  Error fetching user list:", error.message);
      console.log("=".repeat(80));
    }
  });

task("compliance:grant-officer", "Grant compliance officer role")
  .addParam("address", "Address to grant officer role")
  .setAction(async ({ address }, hre) => {
    const complianceRegistry = await hre.ethers.getContract("ComplianceRegistry");

    console.log("\n👮 Granting Compliance Officer Role...\n");
    console.log("=".repeat(80));
    console.log(`Address: ${address}`);
    console.log("=".repeat(80));

    const COMPLIANCE_OFFICER_ROLE = await complianceRegistry.COMPLIANCE_OFFICER_ROLE();

    const tx = await complianceRegistry.grantRole(COMPLIANCE_OFFICER_ROLE, address);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Compliance officer role granted!");
    console.log(`\n👮 ${address} can now manage KYC whitelist`);
  });

task("compliance:revoke-officer", "Revoke compliance officer role")
  .addParam("address", "Address to revoke officer role")
  .setAction(async ({ address }, hre) => {
    const complianceRegistry = await hre.ethers.getContract("ComplianceRegistry");

    console.log("\n👮 Revoking Compliance Officer Role...\n");
    console.log("=".repeat(80));
    console.log(`Address: ${address}`);
    console.log("=".repeat(80));

    const COMPLIANCE_OFFICER_ROLE = await complianceRegistry.COMPLIANCE_OFFICER_ROLE();

    const tx = await complianceRegistry.revokeRole(COMPLIANCE_OFFICER_ROLE, address);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Compliance officer role revoked!");
    console.log(`\n❌ ${address} can no longer manage KYC whitelist`);
  });

task("compliance:is-officer", "Check if an address has compliance officer role")
  .addParam("address", "Address to check")
  .setAction(async ({ address }, hre) => {
    const complianceRegistry = await hre.ethers.getContract("ComplianceRegistry");

    console.log("\n👮 Checking Compliance Officer Status\n");
    console.log("=".repeat(80));
    console.log(`Address: ${address}`);
    console.log("=".repeat(80));

    const COMPLIANCE_OFFICER_ROLE = await complianceRegistry.COMPLIANCE_OFFICER_ROLE();
    const hasRole = await complianceRegistry.hasRole(COMPLIANCE_OFFICER_ROLE, address);

    console.log(`\nCompliance Officer Role: ${hasRole ? "✅ GRANTED" : "❌ NOT GRANTED"}`);
    
    if (hasRole) {
      console.log("\n👮 This address can manage the KYC whitelist");
    } else {
      console.log("\n❌ This address cannot manage the KYC whitelist");
    }

    console.log("\n" + "=".repeat(80));
  });
