/**
 * Generate Cold Wallet for Privacy System
 * 
 * SECURITY:
 * - Generates new cryptographically secure private key
 * - Displays address and key (COPY TO .env IMMEDIATELY)
 * - DO NOT run this on compromised machine
 * - Recommended: Run on air-gapped machine, transfer address only
 */

const { ethers } = require("ethers");
const crypto = require("crypto");

function generateColdWallet() {
    console.log("\n🔐 GENERATING NEW COLD WALLET FOR PRIVACY SYSTEM");
    console.log("=" . repeat(60));
    
    // Generate cryptographically secure random bytes
    const randomBytes = crypto.randomBytes(32);
    const privateKey = "0x" + randomBytes.toString("hex");
    
    // Create wallet
    const wallet = new ethers.Wallet(privateKey);
    
    console.log("\n✅ NEW COLD WALLET GENERATED");
    console.log("=" . repeat(60));
    console.log("\n📍 ADDRESS:");
    console.log(wallet.address);
    console.log("\n🔑 PRIVATE KEY (COPY TO .env IMMEDIATELY):");
    console.log(privateKey);
    
    console.log("\n⚠️  CRITICAL SECURITY INSTRUCTIONS:");
    console.log("=" . repeat(60));
    console.log("1. COPY private key to .env file (PRIVACY_ADMIN_KEY=...)");
    console.log("2. NEVER commit .env to git");
    console.log("3. BACKUP private key to encrypted USB (air-gapped)");
    console.log("4. CLEAR terminal history after this command");
    console.log("5. FUND address with ~10 ETH for deployments");
    console.log("6. MIGRATE to hardware wallet after Phase 1");
    
    console.log("\n📋 NEXT STEPS:");
    console.log("=" . repeat(60));
    console.log("1. Copy address: " + wallet.address);
    console.log("2. Fund from old admin wallet:");
    console.log("   → Send 10 ETH to " + wallet.address);
    console.log("3. Copy private key to .env:");
    console.log("   → PRIVACY_ADMIN_KEY=" + privateKey);
    console.log("4. SECURE DELETION of this output:");
    console.log("   → Clear terminal history");
    console.log("   → Close terminal");
    console.log("5. Run deployment:");
    console.log("   → npm run deploy");
    
    console.log("\n🛡️  HARDWARE WALLET MIGRATION (After Phase 1):");
    console.log("=" . repeat(60));
    console.log("Ledger Nano: Use Ledger Live + Ethereum app");
    console.log("Trezor: Use Trezor Suite + Ethereum");
    console.log("Guide: docs/KEY_ROTATION_PROCEDURE.md");
    
    console.log("\n");
}

// Run generation
generateColdWallet();
