const { ethers } = require('hardhat');
const fs = require('fs');
const path = require('path');

/**
 * Deploy CrossChainBridge contract
 * 
 * Purpose: Enable asset transfers between Unykorn and XRPL chains
 * 
 * Configuration:
 * - Relayers for message verification (3-7 addresses)
 * - Supported tokens (UnyUSD, FractionalRWA, etc.)
 * - Compliance registry integration
 */
async function main() {
  console.log('🌉 Deploying CrossChainBridge Contract...\n');

  const [deployer] = await ethers.getSigners();
  console.log(`Deployer: ${deployer.address}`);
  console.log(`Balance: ${ethers.formatEther(await ethers.provider.getBalance(deployer.address))} ETH\n`);

  // Load existing deployments
  const deploymentsPath = path.join(__dirname, '..', '..', 'deployments', 'unykorn-mainnet-1337.json');
  let deployments = {};
  if (fs.existsSync(deploymentsPath)) {
    deployments = JSON.parse(fs.readFileSync(deploymentsPath, 'utf8'));
  }

  // Verify required contracts are deployed
  if (!deployments.UnyUSDStablecoin || !deployments.FractionalRWA || !deployments.ComplianceRegistry) {
    throw new Error('Required contracts not deployed. Run deployment scripts 01-06 first.');
  }

  // Configuration
  const config = {
    initialRelayers: process.env.RELAYERS ? process.env.RELAYERS.split(',') : [
      deployer.address, // Relayer 1 (deployer)
      '0x70997970C51812dc3A010C7d01b50e0d17dc79C8', // Relayer 2
      '0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC', // Relayer 3
    ],
    supportedTokens: [
      deployments.UnyUSDStablecoin,
      deployments.FractionalRWA,
    ],
    complianceRegistry: deployments.ComplianceRegistry,
  };

  console.log('Configuration:');
  console.log(`  Relayers: ${config.initialRelayers.length}`);
  config.initialRelayers.forEach((r, i) => console.log(`    ${i + 1}. ${r}`));
  console.log(`  Supported Tokens: ${config.supportedTokens.length}`);
  config.supportedTokens.forEach((t, i) => console.log(`    ${i + 1}. ${t}`));
  console.log(`  Compliance Registry: ${config.complianceRegistry}\n`);

  // Deploy CrossChainBridge
  console.log('Deploying CrossChainBridge...');
  const CrossChainBridge = await ethers.getContractFactory('CrossChainBridge');
  
  const bridge = await CrossChainBridge.deploy(
    config.initialRelayers,
    config.supportedTokens,
    config.complianceRegistry
  );

  await bridge.waitForDeployment();
  const bridgeAddress = await bridge.getAddress();

  console.log(`✅ CrossChainBridge deployed at: ${bridgeAddress}\n`);

  // Verify deployment
  console.log('Verifying deployment...');
  const bridgeFee = await bridge.bridgeFee();
  const minAmount = await bridge.minTransferAmount();
  const maxAmount = await bridge.maxTransferAmount();
  const dailyLimit = await bridge.dailyTransferLimit();
  const relayers = await bridge.getRelayers();
  const tokens = await bridge.getSupportedTokens();

  console.log('  Configuration:');
  console.log(`    Bridge Fee: ${ethers.formatEther(bridgeFee)} ETH`);
  console.log(`    Min Transfer: ${ethers.formatEther(minAmount)} tokens`);
  console.log(`    Max Transfer: ${ethers.formatEther(maxAmount)} tokens`);
  console.log(`    Daily Limit: ${ethers.formatEther(dailyLimit)} tokens`);
  console.log(`    Active Relayers: ${relayers.length}`);
  console.log(`    Supported Tokens: ${tokens.length}\n`);

  // Approve bridge on tokens (optional, for testing)
  console.log('Setting up token approvals...');
  const UnyUSD = await ethers.getContractAt('UnyUSDStablecoin', deployments.UnyUSDStablecoin);
  const FractionalRWA = await ethers.getContractAt('FractionalRWA', deployments.FractionalRWA);

  // Grant bridge appropriate roles if needed
  // Note: In production, this should be done through governance
  console.log('  ℹ️  Manual token approval required from users before transfers\n');

  // Save deployment
  deployments.CrossChainBridge = bridgeAddress;
  
  fs.writeFileSync(deploymentsPath, JSON.stringify(deployments, null, 2));
  console.log(`✅ Deployment saved to ${deploymentsPath}\n`);

  // Print summary
  console.log('═══════════════════════════════════════');
  console.log('CrossChainBridge Deployment Summary');
  console.log('═══════════════════════════════════════');
  console.log(`Address:        ${deployments.CrossChainBridge}`);
  console.log(`Relayers:       ${relayers.length}`);
  console.log(`Tokens:         ${tokens.length}`);
  console.log(`Status:         Ready for transfers`);
  console.log('═══════════════════════════════════════\n');

  // Next steps
  console.log('📋 Next Steps:');
  console.log('1. Configure production relayers (not test addresses)');
  console.log('2. Add additional supported tokens if needed');
  console.log('3. Set up relayer message signing service');
  console.log('4. Test lock/mint flow with mock XRPL integration');
  console.log('5. Configure transfer limits for production\n');

  return {
    bridge: bridgeAddress,
  };
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error('❌ Deployment failed:', error);
    process.exit(1);
  });

module.exports = main;
