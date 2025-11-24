const { ethers } = require('hardhat');
const fs = require('fs');
const path = require('path');

/**
 * Deploy XRPLAnchor contract
 * 
 * Purpose: Anchor Unykorn state roots to XRPL ledger for cross-chain verification
 * 
 * Configuration:
 * - Initial validators (3-5 addresses)
 * - XRPL oracle address
 * - Relayer network address
 */
async function main() {
  console.log('🔗 Deploying XRPLAnchor Contract...\n');

  const [deployer] = await ethers.getSigners();
  console.log(`Deployer: ${deployer.address}`);
  console.log(`Balance: ${ethers.formatEther(await ethers.provider.getBalance(deployer.address))} ETH\n`);

  // Load existing deployments
  const deploymentsPath = path.join(__dirname, '..', '..', 'deployments', 'unykorn-mainnet-1337.json');
  let deployments = {};
  if (fs.existsSync(deploymentsPath)) {
    deployments = JSON.parse(fs.readFileSync(deploymentsPath, 'utf8'));
  }

  // Configuration
  const config = {
    initialValidators: process.env.VALIDATORS ? process.env.VALIDATORS.split(',') : [
      deployer.address, // Validator 1 (deployer)
      '0x70997970C51812dc3A010C7d01b50e0d17dc79C8', // Validator 2
      '0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC', // Validator 3
    ],
    xrplOracle: process.env.XRPL_ORACLE || deployer.address, // Use deployer as oracle for now
    relayerNetwork: process.env.RELAYER_NETWORK || deployer.address, // Use deployer as relayer for now
  };

  console.log('Configuration:');
  console.log(`  Validators: ${config.initialValidators.length}`);
  config.initialValidators.forEach((v, i) => console.log(`    ${i + 1}. ${v}`));
  console.log(`  XRPL Oracle: ${config.xrplOracle}`);
  console.log(`  Relayer Network: ${config.relayerNetwork}\n`);

  // Deploy XRPLAnchor
  console.log('Deploying XRPLAnchor...');
  const XRPLAnchor = await ethers.getContractFactory('XRPLAnchor');
  
  const xrplAnchor = await XRPLAnchor.deploy(
    config.initialValidators,
    config.xrplOracle,
    config.relayerNetwork
  );

  await xrplAnchor.waitForDeployment();
  const xrplAnchorAddress = await xrplAnchor.getAddress();

  console.log(`✅ XRPLAnchor deployed at: ${xrplAnchorAddress}\n`);

  // Verify deployment
  console.log('Verifying deployment...');
  const anchorInterval = await xrplAnchor.anchorInterval();
  const minSignatures = await xrplAnchor.minSignatures();
  const anchorFee = await xrplAnchor.anchorFee();
  const validators = await xrplAnchor.getValidators();

  console.log('  Configuration:');
  console.log(`    Anchor Interval: ${anchorInterval} blocks`);
  console.log(`    Min Signatures: ${minSignatures}`);
  console.log(`    Anchor Fee: ${ethers.formatEther(anchorFee)} ETH`);
  console.log(`    Active Validators: ${validators.length}`);
  console.log(`    Oracle: ${await xrplAnchor.xrplOracle()}`);
  console.log(`    Relayer: ${await xrplAnchor.relayerNetwork()}\n`);

  // Save deployment
  deployments.XRPLAnchor = xrplAnchorAddress;
  
  fs.writeFileSync(deploymentsPath, JSON.stringify(deployments, null, 2));
  console.log(`✅ Deployment saved to ${deploymentsPath}\n`);

  // Print summary
  console.log('═══════════════════════════════════════');
  console.log('XRPLAnchor Deployment Summary');
  console.log('═══════════════════════════════════════');
  console.log(`Address:        ${deployments.XRPLAnchor}`);
  console.log(`Validators:     ${validators.length}`);
  console.log(`Status:         Ready for anchoring`);
  console.log('═══════════════════════════════════════\n');

  // Next steps
  console.log('📋 Next Steps:');
  console.log('1. Configure production validators (not test addresses)');
  console.log('2. Deploy XRPL oracle service');
  console.log('3. Set up relayer network');
  console.log('4. Test state anchoring with mock data');
  console.log('5. Integrate with Unykorn block production\n');

  return {
    xrplAnchor: xrplAnchorAddress,
  };
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error('❌ Deployment failed:', error);
    process.exit(1);
  });

module.exports = main;
