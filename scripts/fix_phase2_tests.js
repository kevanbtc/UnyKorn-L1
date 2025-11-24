/**
 * Quick Fix Script for Phase 2 Test Fixtures
 * Run this with: node scripts/fix_phase2_tests.js
 */

const fs = require('fs');
const path = require('path');

// Vault NFT fixture update
const vaultNftPath = path.join(__dirname, '../test/rwa/vault_nft_phase2.spec.js');
let vaultContent = fs.readFileSync(vaultNftPath, 'utf8');
vaultContent = vaultContent.replace(
  /async function deployPhase2Fixture\(\) \{[^}]+return \{ vaultNFT[^}]+\};\s+\}/s,
  `async function deployVaultFixture() {
    const fixture = await deployPhase2Fixture();
    const notary = fixture.user3;
    return {
      vaultNFT: fixture.vaultNFT,
      compliance: fixture.compliance,
      owner: fixture.owner,
      admin: fixture.admin,
      notary,
      user1: fixture.user1,
      user2: fixture.user2
    };
  }`
);
vaultContent = vaultContent.replace(
  /const { expect } = require\("chai"\);\nconst { ethers, upgrades } = require\("hardhat"\);\nconst { loadFixture } = require\("@nomicfoundation\/hardhat-network-helpers"\);/,
  `const { expect } = require("chai");
const { ethers, upgrades } = require("hardhat");
const { loadFixture } = require("@nomicfoundation/hardhat-network-helpers");
const { deployPhase2Fixture } = require("../fixtures/phase2Fixture");`
);
vaultContent = vaultContent.replace(/await loadFixture\(deployPhase2Fixture\)/g, 'await loadFixture(deployVaultFixture)');
fs.writeFileSync(vaultNftPath, vaultContent);
console.log('✅ Fixed vault_nft_phase2.spec.js');

// Fix SystemConfig test references
const systemConfigPath = path.join(__dirname, '../test/rwa/system_config_phase2.spec.js');
let systemContent = fs.readFileSync(systemConfigPath, 'utf8');
systemContent = systemContent.replace(/await loadFixture\(deployPhase2Fixture\)/g, 'await loadFixture(deploySystemConfigFixture)');
fs.writeFileSync(systemConfigPath, systemContent);
console.log('✅ Fixed system_config_phase2.spec.js');

console.log('\n✅ All Phase 2 test fixtures updated!');
