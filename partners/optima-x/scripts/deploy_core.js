const hre = require("hardhat");
const fs = require("fs");
const path = require("path");

/**
 * Deploy Core OPTIMA X Tokens (OUSD, OUSD+, OT-BILL)
 * Network: Unykorn L1 (ChainID 1337)
 */
async function main() {
  console.log("========================================");
  console.log("OPTIMA X™ Core Token Deployment");
  console.log("Network: Unykorn L1 (ChainID 1337)");
  console.log("========================================\n");

  const [deployer] = await hre.ethers.getSigners();
  const deployerAddress = await deployer.getAddress();

  console.log("Deployer address:", deployerAddress);
  console.log("Deployer balance:", hre.ethers.formatEther(await hre.ethers.provider.getBalance(deployerAddress)), "ETH\n");

  // Get network info
  const network = await hre.ethers.provider.getNetwork();
  console.log("Network:", network.name);
  console.log("ChainID:", network.chainId.toString());
  console.log("Block number:", await hre.ethers.provider.getBlockNumber());
  console.log("");

  // ============================================
  // CONFIGURATION
  // ============================================

  const adminWallet = process.env.ADMIN_WALLET_ADDRESS || deployerAddress;
  console.log("Admin wallet:", adminWallet);
  console.log("");

  // Placeholder addresses (replace with real addresses in production)
  const complianceRegistry = process.env.COMPLIANCE_REGISTRY_ADDRESS || deployerAddress; // TODO: Deploy ComplianceRegistry first
  const reserveOracle = process.env.RESERVE_ORACLE_ADDRESS || deployerAddress; // TODO: Deploy ReserveOracle first
  const custodian = process.env.CUSTODIAN_ADDRESS || deployerAddress; // TODO: Set real custodian address
  const treasury = process.env.TREASURY_ADDRESS || deployerAddress; // TODO: Set real treasury address

  console.log("ComplianceRegistry:", complianceRegistry);
  console.log("ReserveOracle:", reserveOracle);
  console.log("Custodian:", custodian);
  console.log("Treasury:", treasury);
  console.log("");

  // ============================================
  // DEPLOY OUSD (OPTIMA USD Stablecoin)
  // ============================================

  console.log("========================================");
  console.log("Deploying OUSD (OPTIMA USD Stablecoin)...");
  console.log("========================================");

  const OUSD = await hre.ethers.getContractFactory("OUSD");
  const ousd = await OUSD.deploy(adminWallet, complianceRegistry, reserveOracle);
  await ousd.waitForDeployment();
  const ousdAddress = await ousd.getAddress();

  console.log("✅ OUSD deployed to:", ousdAddress);
  console.log("   - Name:", await ousd.name());
  console.log("   - Symbol:", await ousd.symbol());
  console.log("   - Decimals:", await ousd.decimals());
  console.log("   - Admin:", adminWallet);
  console.log("");

  // ============================================
  // DEPLOY OUSD+ (Yield-Bearing Note)
  // ============================================

  console.log("========================================");
  console.log("Deploying OUSD+ (Yield-Bearing Note)...");
  console.log("========================================");

  const OUSDPlus = await hre.ethers.getContractFactory("OUSDPlus");
  const ousdPlus = await OUSDPlus.deploy(adminWallet, complianceRegistry, treasury);
  await ousdPlus.waitForDeployment();
  const ousdPlusAddress = await ousdPlus.getAddress();

  console.log("✅ OUSD+ deployed to:", ousdPlusAddress);
  console.log("   - Name:", await ousdPlus.name());
  console.log("   - Symbol:", await ousdPlus.symbol());
  console.log("   - Decimals:", await ousdPlus.decimals());
  console.log("   - Target APY: 4.5-5.5%");
  console.log("   - Minimum Investment: $50,000");
  console.log("");

  // ============================================
  // DEPLOY OT-BILL (T-Bill Fund Token)
  // ============================================

  console.log("========================================");
  console.log("Deploying OT-BILL (T-Bill Fund Token)...");
  console.log("========================================");

  const OTBill = await hre.ethers.getContractFactory("OTBill");
  const otBill = await OTBill.deploy(adminWallet, complianceRegistry, custodian, treasury);
  await otBill.waitForDeployment();
  const otBillAddress = await otBill.getAddress();

  console.log("✅ OT-BILL deployed to:", otBillAddress);
  console.log("   - Name:", await otBill.name());
  console.log("   - Symbol:", await otBill.symbol());
  console.log("   - Decimals:", await otBill.decimals());
  console.log("   - Minimum Investment: $100,000");
  console.log("");

  // ============================================
  // SAVE DEPLOYMENT ADDRESSES
  // ============================================

  const deploymentData = {
    network: network.name,
    chainId: network.chainId.toString(),
    timestamp: new Date().toISOString(),
    deployer: deployerAddress,
    admin: adminWallet,
    contracts: {
      core: {
        OUSD: ousdAddress,
        OUSDPlus: ousdPlusAddress,
        OTBill: otBillAddress,
      },
      infrastructure: {
        complianceRegistry: complianceRegistry,
        reserveOracle: reserveOracle,
        custodian: custodian,
        treasury: treasury,
      },
    },
  };

  const deploymentsDir = path.join(__dirname, "../deployments");
  if (!fs.existsSync(deploymentsDir)) {
    fs.mkdirSync(deploymentsDir, { recursive: true });
  }

  const filename = `deployment-core-${network.chainId}-${Date.now()}.json`;
  const filepath = path.join(deploymentsDir, filename);
  fs.writeFileSync(filepath, JSON.stringify(deploymentData, null, 2));

  console.log("========================================");
  console.log("Deployment data saved to:", filename);
  console.log("========================================\n");

  // ============================================
  // VERIFICATION COMMANDS
  // ============================================

  console.log("========================================");
  console.log("Contract Verification Commands:");
  console.log("========================================");
  console.log(`npx hardhat verify --network unykorn ${ousdAddress} "${adminWallet}" "${complianceRegistry}" "${reserveOracle}"`);
  console.log(`npx hardhat verify --network unykorn ${ousdPlusAddress} "${adminWallet}" "${complianceRegistry}" "${treasury}"`);
  console.log(`npx hardhat verify --network unykorn ${otBillAddress} "${adminWallet}" "${complianceRegistry}" "${custodian}" "${treasury}"`);
  console.log("");

  // ============================================
  // NEXT STEPS
  // ============================================

  console.log("========================================");
  console.log("NEXT STEPS:");
  console.log("========================================");
  console.log("1. Whitelist institutional investors:");
  console.log(`   await ousd.whitelistInstitution("0x...", dailyLimitUsdCents)`);
  console.log("");
  console.log("2. Accredit investors for OUSD+:");
  console.log(`   await ousdPlus.accreditInvestor("0x...")`);
  console.log("");
  console.log("3. Approve QIBs for OT-BILL:");
  console.log(`   await otBill.approveQIB("0x...")`);
  console.log("");
  console.log("4. Update reserve values (OUSD):");
  console.log(`   await ousd.updateReserveValues(tbillValueCents, cashValueCents)`);
  console.log("");
  console.log("5. Set yield rate (OUSD+):");
  console.log(`   await ousdPlus.setYieldRate(500) // 5% APY`);
  console.log("");
  console.log("6. Update NAV (OT-BILL):");
  console.log(`   await otBill.updateNAV(1000000, tbillHoldingsValueCents) // $1.00 NAV`);
  console.log("");
  console.log("7. Deploy WORLDLINE settlement layer:");
  console.log(`   npm run deploy:worldline`);
  console.log("========================================");

  // ============================================
  // DEPLOYMENT SUMMARY
  // ============================================

  console.log("\n========================================");
  console.log("DEPLOYMENT SUMMARY");
  console.log("========================================");
  console.log("Network: Unykorn L1 (ChainID 1337)");
  console.log("Status: ✅ SUCCESS");
  console.log("");
  console.log("Core Tokens:");
  console.log("  OUSD:     ", ousdAddress);
  console.log("  OUSD+:    ", ousdPlusAddress);
  console.log("  OT-BILL:  ", otBillAddress);
  console.log("");
  console.log("Explorer:");
  console.log(`  https://scan.unykorn.org/address/${ousdAddress}`);
  console.log(`  https://scan.unykorn.org/address/${ousdPlusAddress}`);
  console.log(`  https://scan.unykorn.org/address/${otBillAddress}`);
  console.log("========================================\n");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error("❌ Deployment failed:", error);
    process.exit(1);
  });
