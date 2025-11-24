#!/usr/bin/env node
/**
 * Fix test files to match OpenZeppelin v5 contract updates
 */

const fs = require('fs');
const path = require('path');

// Helper to convert country code to hex bytes2
const countryToHex = {
  'US': '0x5553',
  'GB': '0x4742', 
  'CN': '0x434E',
  'SG': '0x5347',
  'DE': '0x4445',
  'FR': '0x4652',
  'JP': '0x4A50'
};

// Fix updateProfile calls
function fixUpdateProfileCalls(content) {
  // Pattern: updateProfile(address, bool, bool, expiry, "XX")
  // New:     updateProfile(address, "0xXXXX", keccak256(...), bool)
  
  Object.entries(countryToHex).forEach(([country, hex]) => {
    // Pattern 1: (addr, true, true, expiry, "XX")
    const pattern1 = new RegExp(
      `updateProfile\\(([^,]+),\\s*true,\\s*true,\\s*[^,]+,\\s*"${country}"\\)`,
      'g'
    );
    content = content.replace(pattern1, 
      `updateProfile($1, "${hex}", ethers.keccak256(ethers.toUtf8Bytes("kyc-data")), true)`
    );
    
    // Pattern 2: (addr, true, false, expiry, "XX")
    const pattern2 = new RegExp(
      `updateProfile\\(([^,]+),\\s*true,\\s*false,\\s*[^,]+,\\s*"${country}"\\)`,
      'g'
    );
    content = content.replace(pattern2,
      `updateProfile($1, "${hex}", ethers.keccak256(ethers.toUtf8Bytes("kyc-data")), false)`
    );
    
    // Pattern 3: (addr, false, *, expiry, "XX") 
    const pattern3 = new RegExp(
      `updateProfile\\(([^,]+),\\s*false,\\s*[^,]+,\\s*[^,]+,\\s*"${country}"\\)`,
      'g'
    );
    content = content.replace(pattern3,
      `updateProfile($1, "${hex}", ethers.keccak256(ethers.toUtf8Bytes("kyc-data")), false)`
    );
  });
  
  return content;
}

// Fix VaultProofNFT constructor
function fixVaultProofNFTConstructor(content) {
  const oldPattern = /const vaultNFT = await VaultProofNFT\.deploy\(owner\.address, await complianceRegistry\.getAddress\(\)\);/g;
  const replacement = `const vaultNFT = await VaultProofNFT.deploy(
      "Unykorn Vault Receipts",
      "UVR",
      "ipfs://"
    );
    
    // Set compliance registry
    await vaultNFT.setComplianceRegistry(await complianceRegistry.getAddress());`;
  
  return content.replace(oldPattern, replacement);
}

// Add COMPLIANCE_ROLE grants
function addComplianceRoleGrant(content) {
  // After ComplianceRegistry deploy, add role grant
  const pattern = /(const compliance = await ComplianceRegistry\.deploy\([^)]+\);)/g;
  const replacement = `$1
    
    // Grant COMPLIANCE_ROLE to admin/owner
    const COMPLIANCE_ROLE = ethers.keccak256(ethers.toUtf8Bytes("COMPLIANCE_ROLE"));
    await compliance.grantRole(COMPLIANCE_ROLE, owner.address || admin.address);`;
  
  return content.replace(pattern, replacement);
}

// Process all test files
const testDir = path.join(__dirname, '..', 'test', 'rwa');
const files = fs.readdirSync(testDir).filter(f => f.endsWith('.spec.js'));

console.log(`\n🔧 Fixing ${files.length} test files...\n`);

files.forEach(file => {
  const filePath = path.join(testDir, file);
  let content = fs.readFileSync(filePath, 'utf8');
  
  const originalLength = content.length;
  
  // Apply fixes
  content = fixUpdateProfileCalls(content);
  content = fixVaultProofNFTConstructor(content);
  content = addComplianceRoleGrant(content);
  
  if (content.length !== originalLength) {
    fs.writeFileSync(filePath, content, 'utf8');
    console.log(`✅ Fixed: ${file}`);
  } else {
    console.log(`⏭️  Skipped: ${file} (no changes needed)`);
  }
});

console.log(`\n✨ Test fix complete!\n`);
