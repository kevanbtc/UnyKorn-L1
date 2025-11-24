#!/usr/bin/env node
/**
 * Comprehensive Test Fixture Update
 * Updates all RWA test fixtures to match OpenZeppelin v5 + new architecture
 */

const fs = require('fs');
const path = require('path');

const testDir = path.join(__dirname, '..', 'test', 'rwa');

console.log('\n🔧 Updating all RWA test fixtures...\n');

// ============================================================================
// FIX COLLATERAL.SPEC.JS
// ============================================================================

const collateralPath = path.join(testDir, 'collateral.spec.js');
let collateral = fs.readFileSync(collateralPath, 'utf8');

// Fix CollateralManager constructor (5 args → 2 args + setters)
collateral = collateral.replace(
  /const collateral = await CollateralManager\.deploy\(\s*owner\.address,\s*await vaultNFT\.getAddress\(\),\s*await compliance\.getAddress\(\),\s*await stablecoin\.getAddress\(\),\s*treasury\.address\s*\);/g,
  `const collateral = await CollateralManager.deploy(
      owner.address,
      treasury.address
    );
    
    // Set contract addresses via setters
    await collateral.setAssetNFT(await vaultNFT.getAddress());
    await collateral.setComplianceRegistry(await compliance.getAddress());
    await collateral.setStablecoin(await stablecoin.getAddress());`
);

fs.writeFileSync(collateralPath, collateral, 'utf8');
console.log('✅ Fixed collateral.spec.js');

// ============================================================================
// FIX RWA_END_TO_END.SPEC.JS
// ============================================================================

const e2ePath = path.join(testDir, 'rwa_end_to_end.spec.js');
let e2e = fs.readFileSync(e2ePath, 'utf8');

// Fix CollateralManager constructor
e2e = e2e.replace(
  /const collateralManager = await CollateralManager\.deploy\(\s*owner\.address,\s*await vaultNFT\.getAddress\(\),\s*await complianceRegistry\.getAddress\(\),\s*await stablecoin\.getAddress\(\),\s*treasury\.address\s*\);/g,
  `const collateralManager = await CollateralManager.deploy(
      owner.address,
      treasury.address
    );
    
    // Set contract addresses
    await collateralManager.setAssetNFT(await vaultNFT.getAddress());
    await collateralManager.setComplianceRegistry(await complianceRegistry.getAddress());
    await collateralManager.setStablecoin(await stablecoin.getAddress());`
);

fs.writeFileSync(e2ePath, e2e, 'utf8');
console.log('✅ Fixed rwa_end_to_end.spec.js');

console.log('\n✨ All test fixtures updated!\n');
console.log('📋 Next steps:');
console.log('  1. Run: npx hardhat test');
console.log('  2. Check for remaining failures');
console.log('  3. Most failures should now be resolved\n');
