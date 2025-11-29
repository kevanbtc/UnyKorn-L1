import { task } from "hardhat/config";
import { ethers } from "ethers";

/**
 * XRPL Gateway Tasks
 * 
 * Cross-ledger integration commands for XRPL trustline bridging:
 * - Register XRPL accounts
 * - Submit trustline proofs
 * - Mint assets from XRPL trustlines
 * - Burn assets and release to XRPL
 * - Verify trustline balances
 */

task("xrpl:register", "Register an XRPL account and link to Unykorn address")
  .addParam("xrpl", "XRPL account address (e.g., rN7n7otQDd6FczFgLdlqtyMVrn3wgzQgML)")
  .addParam("signature", "XRPL signature proving account ownership (hex encoded)")
  .setAction(async ({ xrpl, signature }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const gateway = await hre.ethers.getContract("XRPLGateway");

    console.log("\n🌉 Registering XRPL Account...\n");
    console.log("=".repeat(80));
    console.log(`XRPL Address: ${xrpl}`);
    console.log(`Unykorn Address: ${signer.address}`);
    console.log(`Signature: ${signature}`);
    console.log("=".repeat(80));

    const tx = await gateway.registerXRPLAccount(xrpl, signature);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ XRPL account registered successfully!");
    console.log(`\n🔗 ${xrpl} is now linked to ${signer.address}`);
  });

task("xrpl:submit-proof", "Submit trustline proof from XRPL oracle")
  .addParam("asset", "Asset address on Unykorn")
  .addParam("xrpl", "XRPL account address")
  .addParam("balance", "Trustline balance on XRPL")
  .addParam("hash", "Proof hash (bytes32)")
  .addParam("signature", "Oracle signature (hex encoded)")
  .setAction(async ({ asset, xrpl, balance, hash, signature }, hre) => {
    const gateway = await hre.ethers.getContract("XRPLGateway");

    console.log("\n📋 Submitting Trustline Proof...\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log(`XRPL Address: ${xrpl}`);
    console.log(`Trustline Balance: ${balance}`);
    console.log(`Proof Hash: ${hash}`);
    console.log("=".repeat(80));

    const balanceWei = ethers.parseUnits(balance, 6);

    const tx = await gateway.submitTrustlineProof(
      asset,
      xrpl,
      balanceWei,
      hash,
      signature
    );
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Trustline proof submitted successfully!");
  });

task("xrpl:mint", "Mint Unykorn assets from XRPL trustline")
  .addParam("asset", "Asset address to mint")
  .addParam("amount", "Amount to mint")
  .addParam("proof", "Merkle/cryptographic proof (hex encoded)")
  .setAction(async ({ asset, amount, proof }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const gateway = await hre.ethers.getContract("XRPLGateway");

    console.log("\n🪙 Minting from XRPL...\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log(`Recipient: ${signer.address}`);
    console.log("=".repeat(80));

    const amountWei = ethers.parseUnits(amount, 6);

    const tx = await gateway.mintFromXRPL(asset, amountWei, proof);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Mint successful!");
    console.log(`🪙 ${amount} tokens have been minted to ${signer.address}`);
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);
  });

task("xrpl:burn", "Burn Unykorn assets and release to XRPL")
  .addParam("asset", "Asset address to burn")
  .addParam("amount", "Amount to burn")
  .addParam("destination", "XRPL destination address")
  .setAction(async ({ asset, amount, destination }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const gateway = await hre.ethers.getContract("XRPLGateway");
    const assetContract = await hre.ethers.getContractAt("IERC20", asset);

    console.log("\n🔥 Burning to XRPL...\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log(`XRPL Destination: ${destination}`);
    console.log(`Burner: ${signer.address}`);
    console.log("=".repeat(80));

    const amountWei = ethers.parseUnits(amount, 6);

    // Check allowance
    const allowance = await assetContract.allowance(signer.address, await gateway.getAddress());
    if (allowance < amountWei) {
      console.log("\n📝 Approving asset transfer...");
      const approveTx = await assetContract.approve(await gateway.getAddress(), amountWei);
      await approveTx.wait();
      console.log("✅ Approval confirmed");
    }

    console.log("\n🔥 Executing burn...");
    const tx = await gateway.burnToXRPL(asset, amountWei, destination);
    console.log(`Transaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Burn successful!");
    console.log(`🌉 ${amount} tokens will be released to ${destination} on XRPL`);
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);
  });

task("xrpl:trustline", "View trustline data for an account")
  .addParam("asset", "Asset address")
  .addParam("xrpl", "XRPL account address")
  .setAction(async ({ asset, xrpl }, hre) => {
    const gateway = await hre.ethers.getContract("XRPLGateway");

    console.log("\n🔗 XRPL Trustline Data\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log(`XRPL Address: ${xrpl}`);
    console.log("=".repeat(80));

    try {
      const trustlineData = await gateway.getTrustline(asset, xrpl);
      
      console.log("\nTrustline Information:");
      console.log(`  Balance: ${ethers.formatUnits(trustlineData.balance, 6)}`);
      console.log(`  Last Updated: ${new Date(Number(trustlineData.lastUpdated) * 1000).toISOString()}`);
      console.log(`  Active: ${trustlineData.isActive ? "✅" : "❌"}`);

    } catch (error: any) {
      console.log("⚠️  Error fetching trustline data:", error.message);
    }

    console.log("=".repeat(80));
  });

task("xrpl:account", "View registered XRPL account details")
  .addParam("xrpl", "XRPL account address")
  .setAction(async ({ xrpl }, hre) => {
    const gateway = await hre.ethers.getContract("XRPLGateway");

    console.log("\n👤 XRPL Account Details\n");
    console.log("=".repeat(80));
    console.log(`XRPL Address: ${xrpl}`);
    console.log("=".repeat(80));

    try {
      const accountData = await gateway.getXRPLAccount(xrpl);
      
      console.log("\nAccount Information:");
      console.log(`  Registered: ${accountData.isRegistered ? "✅" : "❌"}`);
      console.log(`  Linked Unykorn Address: ${accountData.evmAddress}`);
      console.log(`  Last Proof: ${new Date(Number(accountData.lastProofTimestamp) * 1000).toISOString()}`);

    } catch (error: any) {
      console.log("⚠️  Error fetching account data:", error.message);
    }

    console.log("=".repeat(80));
  });

task("xrpl:verify-signature", "Verify XRPL signature for testing")
  .addParam("message", "Message hash (bytes32)")
  .addParam("signature", "Signature to verify (hex encoded)")
  .addParam("xrpl", "Expected XRPL address")
  .setAction(async ({ message, signature, xrpl }, hre) => {
    const gateway = await hre.ethers.getContract("XRPLGateway");

    console.log("\n🔍 Verifying XRPL Signature...\n");
    console.log("=".repeat(80));
    console.log(`Message Hash: ${message}`);
    console.log(`Signature: ${signature}`);
    console.log(`Expected XRPL Address: ${xrpl}`);
    console.log("=".repeat(80));

    try {
      const isValid = await gateway.verifyXRPLSignature(message, signature, xrpl);
      
      if (isValid) {
        console.log("\n✅ Signature is VALID");
      } else {
        console.log("\n❌ Signature is INVALID");
      }

    } catch (error: any) {
      console.log("\n⚠️  Error verifying signature:", error.message);
    }

    console.log("=".repeat(80));
  });

task("xrpl:update-proof-interval", "Update minimum proof interval")
  .addParam("interval", "New interval in seconds")
  .setAction(async ({ interval }, hre) => {
    const gateway = await hre.ethers.getContract("XRPLGateway");

    console.log("\n⚙️  Updating Proof Interval...\n");
    console.log("=".repeat(80));
    console.log(`New Interval: ${interval} seconds (${interval / 3600} hours)`);
    console.log("=".repeat(80));

    const tx = await gateway.updateMinProofInterval(interval);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Proof interval updated successfully!");
  });
