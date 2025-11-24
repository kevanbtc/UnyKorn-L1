const { Wallet } = require("ethers");
const fs = require("fs");

const wallet = Wallet.createRandom();

fs.writeFileSync("genesis_private_key.txt", wallet.privateKey);
fs.writeFileSync("genesis_mnemonic.txt", wallet.mnemonic.phrase);

console.log("=== UNYKORN GENESIS WALLET ===");
console.log("Address:", wallet.address);
console.log("Private Key saved to genesis_private_key.txt");
console.log("Mnemonic saved to genesis_mnemonic.txt");
console.log("");
console.log("⚠️  CRITICAL SECURITY REMINDER:");
console.log("1. Save both files to USB drive");
console.log("2. Delete files from this directory after deployment");
console.log("3. Never reuse this wallet for any other purpose");
console.log("4. This wallet becomes the Prime Ancestor - retire immediately after deployment");
