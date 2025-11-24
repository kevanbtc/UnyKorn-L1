const crypto = require('crypto');
const { Wallet } = require('ethers');

// Generate secure random private key
const randomBytes = crypto.randomBytes(32).toString('hex');
const wallet = new Wallet('0x' + randomBytes);

console.log('========================================');
console.log('    UNYKORN SOVEREIGN ADMIN WALLET');
console.log('========================================\n');
console.log('Address:', wallet.address);
console.log('Private Key:', wallet.privateKey);
console.log('\n⚠️  SECURITY INSTRUCTIONS:');
console.log('1. Save private key to USB drive IMMEDIATELY');
console.log('2. Fund with 1 ETH for RWA deployment gas');
console.log('3. This becomes the PERMANENT chain admin');
console.log('4. Store in cold storage - never share');
console.log('5. Remove this script after saving key');
console.log('========================================\n');
