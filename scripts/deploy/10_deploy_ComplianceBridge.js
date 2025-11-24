const { ethers } = require('hardhat');
const fs = require('fs');
const path = require('path');

/**
 * Deploy ComplianceBridge contract
 * 
 * Purpose: Propagate KYC/AML compliance state across chains with privacy preservation
 * 
 * Configuration:
 * - Authorized KYC issuers
 * - Compliance registry integration
 */
async function main() {
  console.log('🛡️  Deploying ComplianceBridge Contract...\n');

  const [deployer] = await ethers.getSigners();
  console.log(`Deployer: ${deployer.address}`);
  console.log(`Balance: ${ethers.formatEther(await ethers.provider.getBalance(deployer.address))} ETH\n`);

  // Load existing deployments
  const deploymentsPath = path.join(__dirname, '..', '..', 'deployments', 'unykorn-mainnet-1337.json');
  let deployments = {};
  if (fs.existsSync(deploymentsPath)) {
    deployments = JSON.parse(fs.readFileSync(deploymentsPath, 'utf8'));
  }

  // Verify ComplianceRegistry is deployed
  if (!deployments.ComplianceRegistry) {
    throw new Error('ComplianceRegistry not deployed. Run script 02_deploy_ComplianceRegistry.js first.');
  }

  // Configuration
  const config = {
    authorizedIssuers: process.env.KYC_ISSUERS ? process.env.KYC_ISSUERS.split(',') : [
      deployer.address, // Issuer 1 (deployer for testing)
      '0x70997970C51812dc3A010C7d01b50e0d17dc79C8', // Issuer 2
    ],
    complianceRegistry: deployments.ComplianceRegistry,
  };

  console.log('Configuration:');
  console.log(`  Authorized Issuers: ${config.authorizedIssuers.length}`);
  config.authorizedIssuers.forEach((issuer, i) => console.log(`    ${i + 1}. ${issuer}`));
  console.log(`  Compliance Registry: ${config.complianceRegistry}\n`);

  // Deploy ComplianceBridge
  console.log('Deploying ComplianceBridge...');
  const ComplianceBridge = await ethers.getContractFactory('ComplianceBridge');
  
  const complianceBridge = await ComplianceBridge.deploy(
    config.authorizedIssuers,
    config.complianceRegistry
  );

  await complianceBridge.waitForDeployment();
  const complianceBridgeAddress = await complianceBridge.getAddress();

  console.log(`✅ ComplianceBridge deployed at: ${complianceBridgeAddress}\n`);

  // Verify deployment
  console.log('Verifying deployment...');
  const expirationPeriod = await complianceBridge.defaultExpirationPeriod();
  const issuers = await complianceBridge.getIssuers();
  const totalAttestations = await complianceBridge.totalAttestations();

  console.log('  Configuration:');
  console.log(`    Expiration Period: ${Number(expirationPeriod) / 86400} days`);
  console.log(`    Authorized Issuers: ${issuers.length}`);
  console.log(`    Total Attestations: ${totalAttestations}`);
  console.log(`    Registry: ${await complianceBridge.complianceRegistry()}\n`);

  // Test attestation (optional)
  if (process.env.TEST_ATTESTATION === 'true') {
    console.log('Issuing test attestation...');
    const testUser = '0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC';
    const testHash = ethers.keccak256(ethers.toUtf8Bytes('TEST_KYC_DATA'));
    
    const tx = await complianceBridge.issueAttestation(
      testUser,
      'US',
      2, // Enhanced compliance
      testHash
    );
    await tx.wait();
    
    const attestation = await complianceBridge.getAttestation(testUser);
    console.log(`  ✅ Test attestation issued for ${testUser}`);
    console.log(`     Jurisdiction: ${attestation.jurisdiction}`);
    console.log(`     Level: ${attestation.level}`);
    console.log(`     Expires: ${new Date(Number(attestation.expiresAt) * 1000).toISOString()}\n`);
  }

  // Save deployment
  deployments.ComplianceBridge = complianceBridgeAddress;
  
  fs.writeFileSync(deploymentsPath, JSON.stringify(deployments, null, 2));
  console.log(`✅ Deployment saved to ${deploymentsPath}\n`);

  // Print summary
  console.log('═══════════════════════════════════════');
  console.log('ComplianceBridge Deployment Summary');
  console.log('═══════════════════════════════════════');
  console.log(`Address:        ${deployments.ComplianceBridge}`);
  console.log(`Issuers:        ${issuers.length}`);
  console.log(`Status:         Ready for attestations`);
  console.log('═══════════════════════════════════════\n');

  // Next steps
  console.log('📋 Next Steps:');
  console.log('1. Configure production KYC issuers (not test addresses)');
  console.log('2. Integrate with KYC provider APIs');
  console.log('3. Set up cross-chain compliance sync');
  console.log('4. Test attestation issuance and verification');
  console.log('5. Configure expiration period for production (current: 365 days)\n');

  return {
    complianceBridge: complianceBridgeAddress,
  };
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error('❌ Deployment failed:', error);
    process.exit(1);
  });

module.exports = main;
