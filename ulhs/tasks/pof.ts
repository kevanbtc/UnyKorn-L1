import { task } from "hardhat/config";
import { ethers } from "ethers";

/**
 * Proof-of-Funds Tasks
 * 
 * Operational commands for PoF attestation management:
 * - Submit PoF attestations
 * - Verify PoF status for assets
 * - View PoF history
 * - Check backing ratios
 * - Manage attestor roles
 */

task("pof:submit", "Submit Proof-of-Funds attestation")
  .addParam("asset", "Asset address")
  .addParam("hash", "Proof hash (IPFS CID or bytes32)")
  .addParam("backed", "Amount of assets backed by proof")
  .addOptionalParam("metadata", "Additional metadata URI (IPFS CID)", "")
  .setAction(async ({ asset, hash, backed, metadata }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const pofRegistry = await hre.ethers.getContract("ProofOfFundsRegistry");

    console.log("\n📋 Submitting Proof-of-Funds...\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log(`Proof Hash: ${hash}`);
    console.log(`Backed Amount: ${backed}`);
    console.log(`Metadata: ${metadata || "None"}`);
    console.log(`Attestor: ${signer.address}`);
    console.log("=".repeat(80));

    const backedWei = ethers.parseUnits(backed, 6);

    // Convert proof hash to bytes32 if it's an IPFS CID
    let proofHash: string;
    if (hash.startsWith("Qm") || hash.startsWith("bafy")) {
      // IPFS CID - convert to bytes32
      proofHash = ethers.keccak256(ethers.toUtf8Bytes(hash));
      console.log(`\n📌 Converted IPFS CID to bytes32: ${proofHash}`);
    } else {
      proofHash = hash;
    }

    const tx = await pofRegistry.submitProof(
      asset,
      proofHash,
      backedWei,
      metadata
    );
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Proof-of-Funds attestation submitted successfully!");
    console.log(`📋 Proof ID: ${proofHash}`);
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);
  });

task("pof:verify", "Verify Proof-of-Funds status for an asset")
  .addParam("asset", "Asset address")
  .setAction(async ({ asset }, hre) => {
    const pofRegistry = await hre.ethers.getContract("ProofOfFundsRegistry");

    console.log("\n🔍 Verifying Proof-of-Funds...\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log("=".repeat(80));

    try {
      const isVerified = await pofRegistry.isAssetVerified(asset);
      
      if (isVerified) {
        console.log("\n✅ Asset has VALID Proof-of-Funds");
        
        const latestProof = await pofRegistry.getLatestProof(asset);
        console.log("\nLatest Proof Details:");
        console.log(`  Proof Hash: ${latestProof.proofHash}`);
        console.log(`  Backed Amount: ${ethers.formatUnits(latestProof.backedAmount, 6)} USDC`);
        console.log(`  Attestor: ${latestProof.attestor}`);
        console.log(`  Timestamp: ${new Date(Number(latestProof.timestamp) * 1000).toISOString()}`);
        console.log(`  Metadata: ${latestProof.metadataURI || "None"}`);

        // Check backing ratio
        const totalSupply = await pofRegistry.getTotalSupply(asset);
        const backingRatio = totalSupply > 0n 
          ? (latestProof.backedAmount * 10000n) / totalSupply 
          : 0n;
        console.log(`\n📊 Backing Ratio: ${Number(backingRatio) / 100}%`);
        
        if (backingRatio >= 10000n) {
          console.log("✅ Fully backed (100%+)");
        } else if (backingRatio >= 8000n) {
          console.log("⚠️  Partially backed (80-100%)");
        } else {
          console.log("🚨 Under-backed (<80%)");
        }

      } else {
        console.log("\n❌ Asset does NOT have valid Proof-of-Funds");
        console.log("⚠️  Asset cannot be used in ULHS until PoF is submitted");
      }

    } catch (error: any) {
      console.log("\n⚠️  Error verifying PoF:", error.message);
    }

    console.log("\n" + "=".repeat(80));
  });

task("pof:history", "View PoF attestation history for an asset")
  .addParam("asset", "Asset address")
  .addOptionalParam("limit", "Maximum number of records to show", "10")
  .setAction(async ({ asset, limit }, hre) => {
    const pofRegistry = await hre.ethers.getContract("ProofOfFundsRegistry");

    console.log("\n📜 Proof-of-Funds History\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log("=".repeat(80));

    try {
      const proofCount = await pofRegistry.getProofCount(asset);
      const maxRecords = Math.min(Number(proofCount), parseInt(limit));

      if (proofCount === 0n) {
        console.log("\n  No PoF attestations found for this asset.");
        console.log("=".repeat(80));
        return;
      }

      console.log(`\nShowing ${maxRecords} of ${proofCount} total attestations:\n`);

      for (let i = 0; i < maxRecords; i++) {
        const proof = await pofRegistry.getProofByIndex(asset, i);
        
        console.log(`${i + 1}. Attestation`);
        console.log(`   Proof Hash: ${proof.proofHash}`);
        console.log(`   Backed Amount: ${ethers.formatUnits(proof.backedAmount, 6)} USDC`);
        console.log(`   Attestor: ${proof.attestor}`);
        console.log(`   Timestamp: ${new Date(Number(proof.timestamp) * 1000).toISOString()}`);
        if (proof.metadataURI) {
          console.log(`   Metadata: ${proof.metadataURI}`);
        }
        console.log();
      }

      console.log("=".repeat(80));

    } catch (error: any) {
      console.log("⚠️  Error fetching PoF history:", error.message);
      console.log("=".repeat(80));
    }
  });

task("pof:backing-ratio", "Calculate backing ratio for an asset")
  .addParam("asset", "Asset address")
  .setAction(async ({ asset }, hre) => {
    const pofRegistry = await hre.ethers.getContract("ProofOfFundsRegistry");

    console.log("\n📊 Asset Backing Ratio\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log("=".repeat(80));

    try {
      const latestProof = await pofRegistry.getLatestProof(asset);
      const totalSupply = await pofRegistry.getTotalSupply(asset);
      
      console.log("\nBalances:");
      console.log(`  Total Circulating Supply: ${ethers.formatUnits(totalSupply, 6)} tokens`);
      console.log(`  Total Backed by PoF: ${ethers.formatUnits(latestProof.backedAmount, 6)} tokens`);
      console.log();

      if (totalSupply > 0n) {
        const backingRatio = (latestProof.backedAmount * 10000n) / totalSupply;
        const percentage = Number(backingRatio) / 100;
        
        console.log(`Backing Ratio: ${percentage}%`);
        console.log();

        if (backingRatio >= 10000n) {
          console.log("✅ STATUS: FULLY BACKED (100%+)");
          console.log("   Asset is fully collateralized and safe to use.");
        } else if (backingRatio >= 9000n) {
          console.log("✅ STATUS: WELL BACKED (90-100%)");
          console.log("   Asset has strong backing, minor shortfall acceptable.");
        } else if (backingRatio >= 8000n) {
          console.log("⚠️  STATUS: ADEQUATELY BACKED (80-90%)");
          console.log("   Asset backing is acceptable but monitor closely.");
        } else if (backingRatio >= 5000n) {
          console.log("🚨 STATUS: UNDER-BACKED (50-80%)");
          console.log("   WARNING: Asset may not be fully collateralized.");
        } else {
          console.log("🚨 STATUS: CRITICALLY UNDER-BACKED (<50%)");
          console.log("   DANGER: Asset is severely under-collateralized!");
        }

      } else {
        console.log("⚠️  No circulating supply yet - backing ratio N/A");
      }

    } catch (error: any) {
      console.log("⚠️  Error calculating backing ratio:", error.message);
    }

    console.log("\n" + "=".repeat(80));
  });

task("pof:grant-attestor", "Grant attestor role to an address")
  .addParam("address", "Address to grant attestor role")
  .setAction(async ({ address }, hre) => {
    const pofRegistry = await hre.ethers.getContract("ProofOfFundsRegistry");

    console.log("\n👤 Granting Attestor Role...\n");
    console.log("=".repeat(80));
    console.log(`Address: ${address}`);
    console.log("=".repeat(80));

    const ATTESTOR_ROLE = await pofRegistry.ATTESTOR_ROLE();

    const tx = await pofRegistry.grantRole(ATTESTOR_ROLE, address);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Attestor role granted successfully!");
    console.log(`\n👤 ${address} can now submit PoF attestations`);
  });

task("pof:revoke-attestor", "Revoke attestor role from an address")
  .addParam("address", "Address to revoke attestor role")
  .setAction(async ({ address }, hre) => {
    const pofRegistry = await hre.ethers.getContract("ProofOfFundsRegistry");

    console.log("\n👤 Revoking Attestor Role...\n");
    console.log("=".repeat(80));
    console.log(`Address: ${address}`);
    console.log("=".repeat(80));

    const ATTESTOR_ROLE = await pofRegistry.ATTESTOR_ROLE();

    const tx = await pofRegistry.revokeRole(ATTESTOR_ROLE, address);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Attestor role revoked successfully!");
    console.log(`\n❌ ${address} can no longer submit PoF attestations`);
  });

task("pof:is-attestor", "Check if an address has attestor role")
  .addParam("address", "Address to check")
  .setAction(async ({ address }, hre) => {
    const pofRegistry = await hre.ethers.getContract("ProofOfFundsRegistry");

    console.log("\n👤 Checking Attestor Status\n");
    console.log("=".repeat(80));
    console.log(`Address: ${address}`);
    console.log("=".repeat(80));

    const ATTESTOR_ROLE = await pofRegistry.ATTESTOR_ROLE();
    const hasRole = await pofRegistry.hasRole(ATTESTOR_ROLE, address);

    console.log(`\nAttestor Role: ${hasRole ? "✅ GRANTED" : "❌ NOT GRANTED"}`);
    
    if (hasRole) {
      console.log("\n👤 This address can submit PoF attestations");
    } else {
      console.log("\n❌ This address cannot submit PoF attestations");
    }

    console.log("\n" + "=".repeat(80));
  });
