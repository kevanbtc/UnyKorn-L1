#!/usr/bin/env node
/**
 * Final comprehensive fix for all test files
 */

const fs = require('fs');
const path = require('path');

const testDir = path.join(__dirname, '..', 'test', 'rwa');

// Fix compliance.spec.js comprehensively
const compliancePath = path.join(testDir, 'compliance.spec.js');
let compliance = fs.readFileSync(compliancePath, 'utf8');

// Remove all escaped quotes
compliance = compliance.replace(/\\"/g, '"');

// Fix all broken updateProfile patterns
compliance = compliance.replace(
  /updateProfile\(\s*,\s*"0x5553",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-user1[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), $1)'
);

compliance = compliance.replace(
  /updateProfile\(\s*,\s*"0x5553",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-user2[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), $1)'
);

compliance = compliance.replace(
  /updateProfile\(\s*,\s*"0x4742",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-user[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(user1.address, "0x4742", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), $1)'
);

compliance = compliance.replace(
  /updateProfile\(\s*,\s*"0x5553",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-user3[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(user3.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user3")), $1)'
);

fs.writeFileSync(compliancePath, compliance, 'utf8');
console.log('✅ Fixed compliance.spec.js');

// Fix collateral.spec.js
const collateralPath = path.join(testDir, 'collateral.spec.js');
let collateral = fs.readFileSync(collateralPath, 'utf8');

// Remove escaped quotes
collateral = collateral.replace(/\\"/g, '"');

// Fix any remaining broken patterns
collateral = collateral.replace(
  /updateProfile\(\s*,\s*"0x5553",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-user1[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), $1)'
);

collateral = collateral.replace(
  /updateProfile\(\s*,\s*"0x5553",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-user2[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), $1)'
);

fs.writeFileSync(collateralPath, collateral, 'utf8');
console.log('✅ Fixed collateral.spec.js');

// Fix fractional_rwa.spec.js
const fractionalPath = path.join(testDir, 'fractional_rwa.spec.js');
let fractional = fs.readFileSync(fractionalPath, 'utf8');

// Remove escaped quotes
fractional = fractional.replace(/\\"/g, '"');

// Fix broken patterns
fractional = fractional.replace(
  /updateProfile\(\s*,\s*"0x5553",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-user1[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(user1.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user1")), $1)'
);

fractional = fractional.replace(
  /updateProfile\(\s*,\s*"0x5553",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-user2[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(user2.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-user2")), $1)'
);

fractional = fractional.replace(
  /updateProfile\(\s*,\s*"0x4742",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-user3[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(user3.address, "0x4742", ethers.keccak256(ethers.toUtf8Bytes("kyc-user3")), $1)'
);

fs.writeFileSync(fractionalPath, fractional, 'utf8');
console.log('✅ Fixed fractional_rwa.spec.js');

// Fix rwa_end_to_end.spec.js
const e2ePath = path.join(testDir, 'rwa_end_to_end.spec.js');
let e2e = fs.readFileSync(e2ePath, 'utf8');

// Remove escaped quotes
e2e = e2e.replace(/\\"/g, '"');

// Fix broken patterns with alice/bob/charlie
e2e = e2e.replace(
  /updateProfile\(\s*,\s*"0x5553",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-alice[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(alice.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-alice")), $1)'
);

e2e = e2e.replace(
  /updateProfile\(\s*,\s*"0x5553",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-bob[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(bob.address, "0x5553", ethers.keccak256(ethers.toUtf8Bytes("kyc-bob")), $1)'
);

e2e = e2e.replace(
  /updateProfile\(\s*,\s*"0x4742",\s*ethers\.keccak256\(ethers\.toUtf8Bytes\("kyc-charlie[^"]*"\)\),\s*(true|false)\)/g,
  'updateProfile(charlie.address, "0x4742", ethers.keccak256(ethers.toUtf8Bytes("kyc-charlie")), $1)'
);

fs.writeFileSync(e2ePath, e2e, 'utf8');
console.log('✅ Fixed rwa_end_to_end.spec.js');

// Fix stablecoin.spec.js
const stablecoinPath = path.join(testDir, 'stablecoin.spec.js');
let stablecoin = fs.readFileSync(stablecoinPath, 'utf8');

// Remove escaped quotes
stablecoin = stablecoin.replace(/\\"/g, '"');

fs.writeFileSync(stablecoinPath, stablecoin, 'utf8');
console.log('✅ Fixed stablecoin.spec.js');

console.log('\n✨ All test files comprehensively fixed!\n');
