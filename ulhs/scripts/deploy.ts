import { ethers } from 'ethers';
import * as dotenv from 'dotenv';

dotenv.config();

/**
 * Deploy complete Unykorn Liquidity Hub System
 * 
 * Deployment Order:
 * 1. Core Registries (Hub, Asset, PoF, Compliance)
 * 2. LiquidityHub instances (e.g., ULH-Stable, ULH-Prime)
 * 3. SpokeBase instances (e.g., CelticSpoke, FTHSpoke)
 * 4. Asset registration and oracle configuration
 */

async function main() {
  const provider = new ethers.JsonRpcProvider(process.env.RPC_URL || 'https://rpc.unykorn.org');
  const wallet = new ethers.Wallet(process.env.PRIVATE_KEY!, provider);
  
  console.log('🚀 Deploying Unykorn Liquidity Hub System...');
  console.log(`Deployer: ${wallet.address}`);
  
  // Step 1: Deploy HubRegistry
  console.log('\n📋 Step 1: Deploying HubRegistry...');
  const HubRegistry = await ethers.getContractFactory('HubRegistry', wallet);
  const hubRegistry = await HubRegistry.deploy();
  await hubRegistry.waitForDeployment();
  const hubRegistryAddress = await hubRegistry.getAddress();
  console.log(`✅ HubRegistry deployed: ${hubRegistryAddress}`);
  
  // Initialize HubRegistry
  await hubRegistry.initialize(wallet.address);
  console.log('✅ HubRegistry initialized');
  
  // Step 2: Deploy AssetRegistry
  console.log('\n📋 Step 2: Deploying AssetRegistry...');
  const AssetRegistry = await ethers.getContractFactory('AssetRegistry', wallet);
  const assetRegistry = await AssetRegistry.deploy();
  await assetRegistry.waitForDeployment();
  const assetRegistryAddress = await assetRegistry.getAddress();
  console.log(`✅ AssetRegistry deployed: ${assetRegistryAddress}`);
  
  await assetRegistry.initialize(wallet.address);
  console.log('✅ AssetRegistry initialized');
  
  // Step 3: Deploy ProofOfFundsRegistry
  console.log('\n📋 Step 3: Deploying ProofOfFundsRegistry...');
  const ProofOfFundsRegistry = await ethers.getContractFactory('ProofOfFundsRegistry', wallet);
  const pofRegistry = await ProofOfFundsRegistry.deploy();
  await pofRegistry.waitForDeployment();
  const pofRegistryAddress = await pofRegistry.getAddress();
  console.log(`✅ ProofOfFundsRegistry deployed: ${pofRegistryAddress}`);
  
  await pofRegistry.initialize(wallet.address);
  console.log('✅ ProofOfFundsRegistry initialized');
  
  // Step 4: Deploy ComplianceRegistry
  console.log('\n📋 Step 4: Deploying ComplianceRegistry...');
  const ComplianceRegistry = await ethers.getContractFactory('ComplianceRegistry', wallet);
  const complianceRegistry = await ComplianceRegistry.deploy();
  await complianceRegistry.waitForDeployment();
  const complianceRegistryAddress = await complianceRegistry.getAddress();
  console.log(`✅ ComplianceRegistry deployed: ${complianceRegistryAddress}`);
  
  await complianceRegistry.initialize(wallet.address);
  console.log('✅ ComplianceRegistry initialized');
  
  // Step 5: Deploy LiquidityHub (ULH-Stable)
  console.log('\n📋 Step 5: Deploying LiquidityHub (ULH-Stable)...');
  const LiquidityHub = await ethers.getContractFactory('LiquidityHub', wallet);
  const liquidityHubStable = await LiquidityHub.deploy();
  await liquidityHubStable.waitForDeployment();
  const liquidityHubStableAddress = await liquidityHubStable.getAddress();
  console.log(`✅ LiquidityHub (Stable) deployed: ${liquidityHubStableAddress}`);
  
  await liquidityHubStable.initialize(
    'Unykorn Stable Hub',
    wallet.address,
    ethers.parseEther('100000000'), // $100M cap
    9 // 0.09% flash loan fee
  );
  console.log('✅ LiquidityHub (Stable) initialized');
  
  // Register Hub in HubRegistry
  await hubRegistry.registerHub(liquidityHubStableAddress, 'Unykorn Stable Hub', 'Stable');
  console.log('✅ Hub registered in HubRegistry');
  
  // Summary
  console.log('\n\n🎉 ULHS Core Deployment Complete!');
  console.log('=====================================');
  console.log(`HubRegistry: ${hubRegistryAddress}`);
  console.log(`AssetRegistry: ${assetRegistryAddress}`);
  console.log(`ProofOfFundsRegistry: ${pofRegistryAddress}`);
  console.log(`ComplianceRegistry: ${complianceRegistryAddress}`);
  console.log(`LiquidityHub (Stable): ${liquidityHubStableAddress}`);
  console.log('=====================================');
  
  console.log('\n📝 Next steps:');
  console.log('1. Deploy Spoke contracts (scripts/deploySpoke.ts)');
  console.log('2. Register assets (scripts/registerAssets.ts)');
  console.log('3. Configure oracles and PoF');
  console.log('4. Set up compliance whitelist');
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
