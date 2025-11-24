const { ethers, upgrades } = require("hardhat");

/**
 * Upgrade Management Script
 * 
 * Handles transparent proxy upgrades with timelock governance:
 * - Deploy new implementation
 * - Schedule upgrade via timelock
 * - Execute upgrade after delay
 * - Verify upgrade success
 */

async function main() {
  console.log("🔄 UNYKORN PROXY UPGRADE SYSTEM\n");
  console.log("=" .repeat(80));

  const [deployer] = await ethers.getSigners();
  console.log(`\n📝 Deployer: ${deployer.address}`);
  console.log(`💰 Balance: ${ethers.formatEther(await ethers.provider.getBalance(deployer.address))} ETH\n`);

  // Configuration
  const MIN_DELAY = 48 * 60 * 60; // 48 hours
  const PROPOSERS = [deployer.address]; // Multisig in production
  const EXECUTORS = [deployer.address]; // Multisig in production
  const ADMIN = deployer.address; // Timelock itself in production

  // Step 1: Deploy Timelock Controller
  console.log("⏰ Deploying Timelock Controller...");
  
  const TimelockController = await ethers.getContractFactory("UnykornUpgradeGovernance");
  const timelock = await TimelockController.deploy(PROPOSERS, EXECUTORS, ADMIN);
  await timelock.waitForDeployment();
  
  const timelockAddress = await timelock.getAddress();
  console.log(`✅ Timelock deployed: ${timelockAddress}\n`);

  // Step 2: Deploy ProxyAdmin
  console.log("🔐 Deploying ProxyAdmin...");
  
  const ProxyAdmin = await ethers.getContractFactory("UnykornProxyAdmin");
  const proxyAdmin = await ProxyAdmin.deploy(timelockAddress);
  await proxyAdmin.waitForDeployment();
  
  const proxyAdminAddress = await proxyAdmin.getAddress();
  console.log(`✅ ProxyAdmin deployed: ${proxyAdminAddress}\n`);

  // Step 3: Grant roles
  console.log("🎭 Setting up role-based access control...");
  
  const UPGRADE_ROLE = ethers.keccak256(ethers.toUtf8Bytes("UPGRADE_ROLE"));
  const GUARDIAN_ROLE = ethers.keccak256(ethers.toUtf8Bytes("GUARDIAN_ROLE"));
  
  await proxyAdmin.grantRole(UPGRADE_ROLE, timelockAddress);
  console.log(`✅ Granted UPGRADE_ROLE to Timelock`);
  
  await proxyAdmin.grantRole(GUARDIAN_ROLE, deployer.address);
  console.log(`✅ Granted GUARDIAN_ROLE to deployer\n`);

  // Step 4: Example - Deploy implementation for SystemConfig
  console.log("📦 Deploying example implementation (SystemConfig)...");
  
  const SystemConfig = await ethers.getContractFactory("SystemConfig");
  const implementation = await SystemConfig.deploy();
  await implementation.waitForDeployment();
  
  const implAddress = await implementation.getAddress();
  console.log(`✅ Implementation deployed: ${implAddress}\n`);

  // Step 5: Deploy Transparent Proxy
  console.log("🔗 Deploying Transparent Proxy...");
  
  const initData = SystemConfig.interface.encodeFunctionData("initialize", [
    deployer.address,
    1000, // Platform fee: 10%
    ethers.parseEther("100"), // Min collateral: 100 USD
    ethers.parseEther("10000") // Travel rule threshold: $10,000
  ]);
  
  const TransparentProxy = await ethers.getContractFactory("TransparentUpgradeableProxy");
  const proxy = await TransparentProxy.deploy(
    implAddress,
    proxyAdminAddress,
    initData
  );
  await proxy.waitForDeployment();
  
  const proxyAddress = await proxy.getAddress();
  console.log(`✅ Proxy deployed: ${proxyAddress}\n`);

  // Verify proxy setup
  console.log("🔍 Verifying proxy configuration...");
  
  const systemConfig = SystemConfig.attach(proxyAddress);
  const platformFee = await systemConfig.platformFeeBPS();
  console.log(`  Platform Fee: ${platformFee} BPS`);
  
  const minCollateral = await systemConfig.minCollateralRatio();
  console.log(`  Min Collateral: ${minCollateral} BPS`);
  
  console.log(`✅ Proxy operational\n`);

  // Step 6: Demonstrate upgrade process
  console.log("=" .repeat(80));
  console.log("\n🔄 UPGRADE PROCESS DEMONSTRATION\n");

  console.log("📋 To upgrade this proxy:\n");
  console.log("1. Deploy new implementation:");
  console.log(`   const NewImplementation = await ethers.getContractFactory("SystemConfigV2");`);
  console.log(`   const newImpl = await NewImplementation.deploy();`);
  console.log(`   await newImpl.waitForDeployment();\n`);

  console.log("2. Schedule upgrade (48-hour timelock):");
  console.log(`   const salt = ethers.randomBytes(32);`);
  console.log(`   const tx = await timelock.scheduleUpgrade(`);
  console.log(`     "${proxyAdminAddress}",`);
  console.log(`     "${proxyAddress}",`);
  console.log(`     newImplAddress,`);
  console.log(`     salt`);
  console.log(`   );`);
  console.log(`   await tx.wait();\n`);

  console.log("3. Wait 48 hours for timelock...\n");

  console.log("4. Execute upgrade:");
  console.log(`   const tx = await timelock.executeUpgrade(`);
  console.log(`     "${proxyAdminAddress}",`);
  console.log(`     "${proxyAddress}",`);
  console.log(`     newImplAddress,`);
  console.log(`     salt`);
  console.log(`   );`);
  console.log(`   await tx.wait();\n`);

  console.log("5. Verify upgrade:");
  console.log(`   const currentImpl = await proxyAdmin.getProxyImplementation("${proxyAddress}");`);
  console.log(`   console.log("Current implementation:", currentImpl);\n`);

  // Save deployment info
  const fs = require('fs');
  const deploymentInfo = {
    network: (await ethers.provider.getNetwork()).name,
    chainId: (await ethers.provider.getNetwork()).chainId.toString(),
    timestamp: new Date().toISOString(),
    deployer: deployer.address,
    contracts: {
      timelock: timelockAddress,
      proxyAdmin: proxyAdminAddress,
      implementation: {
        SystemConfig: implAddress
      },
      proxies: {
        SystemConfig: proxyAddress
      }
    },
    configuration: {
      timelockDelay: MIN_DELAY,
      proposers: PROPOSERS,
      executors: EXECUTORS
    }
  };

  const outputPath = `deployments/proxy-upgrade-system.json`;
  fs.writeFileSync(outputPath, JSON.stringify(deploymentInfo, null, 2));
  console.log(`💾 Deployment info saved: ${outputPath}\n`);

  console.log("=" .repeat(80));
  console.log("\n✅ UPGRADE SYSTEM DEPLOYED SUCCESSFULLY\n");
  
  console.log("📝 Summary:");
  console.log(`  Timelock:    ${timelockAddress}`);
  console.log(`  ProxyAdmin:  ${proxyAdminAddress}`);
  console.log(`  Example Proxy: ${proxyAddress}`);
  console.log(`  Min Delay:   ${MIN_DELAY / 3600} hours`);
  console.log();
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
