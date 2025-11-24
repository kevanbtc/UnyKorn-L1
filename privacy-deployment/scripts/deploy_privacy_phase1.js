const hre = require("hardhat");
const fs = require("fs");
const path = require("path");

/**
 * Deploy Privacy System - Phase 1
 * 
 * Deploys:
 * 1. TreasuryPrivacy - Hides vault details, exposes only solvency
 * 2. CompliancePrivate - Zero-knowledge compliance proofs
 * 3. PrivateVaultProof - Removes metadata exposure from NFTs
 * 
 * SECURITY:
 * - Uses NEW cold wallet (separate from treasury admin)
 * - Grants roles to deployment address
 * - Saves addresses to privacy_addresses.json
 */

async function main() {
    console.log("\n🜁 UNYKORN PRIVACY SYSTEM - PHASE 1 DEPLOYMENT");
    console.log("=".repeat(60));
    
    const [deployer] = await hre.ethers.getSigners();
    const balance = await hre.ethers.provider.getBalance(deployer.address);
    
    console.log("\n📍 Deployer:", deployer.address);
    console.log("💰 Balance:", hre.ethers.formatEther(balance), "ETH");
    console.log("⛓️  Network:", hre.network.name);
    console.log("🔗 Chain ID:", hre.network.config.chainId);
    
    if (parseFloat(hre.ethers.formatEther(balance)) < 0.1) {
        console.log("\n❌ ERROR: Insufficient balance for deployment");
        console.log("Fund deployer with at least 0.5 ETH");
        process.exit(1);
    }
    
    console.log("\n⏳ Starting deployment...\n");
    
    // Deploy contracts
    const deploymentResults = {};
    
    // 1. Deploy TreasuryPrivacy
    console.log("📦 Deploying TreasuryPrivacy...");
    const TreasuryPrivacy = await hre.ethers.getContractFactory("TreasuryPrivacy");
    const treasuryPrivacy = await TreasuryPrivacy.deploy(deployer.address);
    await treasuryPrivacy.waitForDeployment();
    const treasuryPrivacyAddress = await treasuryPrivacy.getAddress();
    deploymentResults.TreasuryPrivacy = treasuryPrivacyAddress;
    console.log("✅ TreasuryPrivacy:", treasuryPrivacyAddress);
    
    // 2. Deploy CompliancePrivate
    console.log("\n📦 Deploying CompliancePrivate...");
    const CompliancePrivate = await hre.ethers.getContractFactory("CompliancePrivate");
    const compliancePrivate = await CompliancePrivate.deploy(deployer.address);
    await compliancePrivate.waitForDeployment();
    const compliancePrivateAddress = await compliancePrivate.getAddress();
    deploymentResults.CompliancePrivate = compliancePrivateAddress;
    console.log("✅ CompliancePrivate:", compliancePrivateAddress);
    
    // 3. Deploy PrivateVaultProof
    console.log("\n📦 Deploying PrivateVaultProof...");
    const PrivateVaultProof = await hre.ethers.getContractFactory("PrivateVaultProof");
    const privateVaultProof = await PrivateVaultProof.deploy(deployer.address);
    await privateVaultProof.waitForDeployment();
    const privateVaultProofAddress = await privateVaultProof.getAddress();
    deploymentResults.PrivateVaultProof = privateVaultProofAddress;
    console.log("✅ PrivateVaultProof:", privateVaultProofAddress);
    
    // Save deployment addresses
    const outputPath = path.join(__dirname, "..", "privacy_addresses.json");
    const output = {
        network: hre.network.name,
        chainId: hre.network.config.chainId,
        deployer: deployer.address,
        timestamp: new Date().toISOString(),
        contracts: deploymentResults
    };
    
    fs.writeFileSync(outputPath, JSON.stringify(output, null, 2));
    console.log("\n💾 Deployment addresses saved to:", outputPath);
    
    // Verification info
    console.log("\n🔍 CONTRACT VERIFICATION:");
    console.log("=".repeat(60));
    console.log("TreasuryPrivacy:", treasuryPrivacyAddress);
    console.log("CompliancePrivate:", compliancePrivateAddress);
    console.log("PrivateVaultProof:", privateVaultProofAddress);
    
    // Configuration instructions
    console.log("\n📋 NEXT STEPS:");
    console.log("=".repeat(60));
    console.log("1. Grant oracle role to validator addresses:");
    console.log("   → npm run configure");
    console.log("2. Update explorer configuration:");
    console.log("   → Update scan.unykorn.org with privacy addresses");
    console.log("3. Test privacy hardening:");
    console.log("   → Verify public functions return aggregates only");
    console.log("4. Migrate to hardware wallet:");
    console.log("   → Transfer admin roles to Ledger/Trezor");
    console.log("5. Document deployment:");
    console.log("   → Update docs/PHASE1_DEPLOYMENT_GUIDE.md");
    
    console.log("\n✅ PHASE 1 DEPLOYMENT COMPLETE");
    console.log("=".repeat(60));
    console.log("🕶️  Unykorn Privacy System is now operational");
    console.log("\n");
}

main()
    .then(() => process.exit(0))
    .catch((error) => {
        console.error("\n❌ DEPLOYMENT FAILED:");
        console.error(error);
        process.exit(1);
    });
