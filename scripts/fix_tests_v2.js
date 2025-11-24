#!/usr/bin/env node
/**
 * Fix corrupted test files - manual approach
 */

const fs = require('fs');
const path = require('path');

const testDir = path.join(__dirname, '..', 'test', 'rwa');

// Fix collateral.spec.js
const collateralPath = path.join(testDir, 'collateral.spec.js');
let collateral = fs.readFileSync(collateralPath, 'utf8');

// Fix broken updateProfile calls
collateral = collateral.replace(
  /await compliance\.updateProfile\(, \\"0x5553\\", ethers\.keccak256\(ethers\.toUtf8Bytes\(\\"kyc-user1\.address\\"\)\), true\);/g,
  'await compliance.updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), true);'
);

collateral = collateral.replace(
  /await compliance\.updateProfile\(, \\"0x5553\\", ethers\.keccak256\(ethers\.toUtf8Bytes\(\\"kyc-user2\.address\\"\)\), true\);/g,
  'await compliance.updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), true);'
);

// Fix VaultProofNFT constructor
collateral = collateral.replace(
  /const vaultNFT = await VaultProofNFT\.deploy\(owner\.address, await compliance\.getAddress\(\)\);/g,
  `const vaultNFT = await VaultProofNFT.deploy(
      "Unykorn Vault Receipts",
      "UVR",
      "ipfs://"
    );
    await vaultNFT.setComplianceRegistry(await compliance.getAddress());`
);

fs.writeFileSync(collateralPath, collateral, 'utf8');
console.log('✅ Fixed collateral.spec.js');

// Fix fractional_rwa.spec.js
const fractionalPath = path.join(testDir, 'fractional_rwa.spec.js');
let fractional = fs.readFileSync(fractionalPath, 'utf8');

// Fix any broken updateProfile patterns
fractional = fractional.replace(
  /await compliance\.updateProfile\(, \\"0x5553\\", ethers\.keccak256\(ethers\.toUtf8Bytes\(\\"kyc-[^"]+\\"\)\), (true|false)\);/g,
  (match, accredited) => {
    if (match.includes('user1')) return `await compliance.updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), ${accredited});`;
    if (match.includes('user2')) return `await compliance.updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), ${accredited});`;
    if (match.includes('user3')) return `await compliance.updateProfile(user3.address, "0x4742", ethers.keccak256(ethers.toUtf8Bytes("kyc-user3")), ${accredited});`;
    return match;
  }
);

// Fix VaultProofNFT constructor
fractional = fractional.replace(
  /const vaultNFT = await VaultProofNFT\.deploy\(owner\.address, await compliance\.getAddress\(\)\);/g,
  `const vaultNFT = await VaultProofNFT.deploy(
      "Unykorn Vault Receipts",
      "UVR",
      "ipfs://"
    );
    await vaultNFT.setComplianceRegistry(await compliance.getAddress());`
);

fs.writeFileSync(fractionalPath, fractional, 'utf8');
console.log('✅ Fixed fractional_rwa.spec.js');

// Fix rwa_end_to_end.spec.js
const e2ePath = path.join(testDir, 'rwa_end_to_end.spec.js');
let e2e = fs.readFileSync(e2ePath, 'utf8');

// Fix VaultProofNFT constructor
e2e = e2e.replace(
  /const vaultNFT = await VaultProofNFT\.deploy\(owner\.address, await compliance\.getAddress\(\)\);/g,
  `const vaultNFT = await VaultProofNFT.deploy(
      "Unykorn Vault Receipts",
      "UVR",
      "ipfs://"
    );
    await vaultNFT.setComplianceRegistry(await compliance.getAddress());`
);

// Fix any broken updateProfile patterns
e2e = e2e.replace(
  /await compliance\.updateProfile\(, \\"0x5553\\", ethers\.keccak256\(ethers\.toUtf8Bytes\(\\"kyc-[^"]+\\"\)\), (true|false)\);/g,
  (match, accredited) => {
    if (match.includes('alice')) return `await compliance.updateProfile(alice.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-alice")), ${accredited});`;
    if (match.includes('bob')) return `await compliance.updateProfile(bob.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-bob")), ${accredited});`;
    if (match.includes('charlie')) return `await compliance.updateProfile(charlie.address, "0x4742", ethers.keccak256(ethers.toUtf8Bytes("kyc-charlie")), ${accredited});`;
    return match;
  }
);

fs.writeFileSync(e2ePath, e2e, 'utf8');
console.log('✅ Fixed rwa_end_to_end.spec.js');

console.log('\n✨ All test files fixed!\n');
