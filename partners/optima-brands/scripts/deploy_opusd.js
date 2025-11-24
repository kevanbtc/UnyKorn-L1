const hre = require("hardhat");
const fs = require("fs");
const path = require("path");

/**
 * Deploy OPUSD - Optima USD Stablecoin
 * 
 * Universal payment rail for all Optima International Brands
 * 
 * Issuer: Optima Financial
 * Treasury: Optima Global Holdings
 * Built on: Unykorn L1 (ChainID 1337)
 */

async function main() {
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("💵 Deploying OPUSD Stablecoin to Unykorn L1");
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("");

  const [deployer] = await hre.ethers.getSigners();
  console.log("Deploying with account:", deployer.address);
  
  const balance = await hre.ethers.provider.getBalance(deployer.address);
  console.log("Account balance:", hre.ethers.formatEther(balance), "ETH");
  console.log("");

  // Get configuration from environment
  const adminAddress = process.env.ADMIN_ADDRESS || deployer.address;
  const feeCollector = process.env.FEE_COLLECTOR_ADDRESS || deployer.address;
  
  // Use existing OptimaGlobal.ai compliance registry or deploy new
  let complianceRegistryAddress = process.env.COMPLIANCE_REGISTRY_ADDRESS;
  
  if (!complianceRegistryAddress || complianceRegistryAddress === "0x0000000000000000000000000000000000000000") {
    console.log("⚠️  No ComplianceRegistry found. Deploying new one...");
    
    // Import from optima-x directory
    const ComplianceRegistry = await hre.ethers.getContractFactory("ComplianceRegistry");
    const complianceRegistry = await ComplianceRegistry.deploy(adminAddress);
    await complianceRegistry.waitForDeployment();
    complianceRegistryAddress = await complianceRegistry.getAddress();
    
    console.log("✅ ComplianceRegistry deployed:", complianceRegistryAddress);
    console.log("");
  } else {
    console.log("✅ Using existing ComplianceRegistry:", complianceRegistryAddress);
    console.log("");
  }

  console.log("Configuration:");
  console.log("- Admin:", adminAddress);
  console.log("- Fee Collector:", feeCollector);
  console.log("- Compliance Registry:", complianceRegistryAddress);
  console.log("");

  // Deploy OPUSD
  console.log("💵 Deploying OPUSD stablecoin...");
  const OPUSD = await hre.ethers.getContractFactory("OPUSD");
  const opusd = await OPUSD.deploy(
    adminAddress,
    complianceRegistryAddress,
    feeCollector
  );
  await opusd.waitForDeployment();
  const opusdAddress = await opusd.getAddress();
  
  console.log("✅ OPUSD deployed to:", opusdAddress);
  console.log("");

  // Configure circuit breakers
  const dailyMintLimit = process.env.OPUSD_DAILY_MINT_LIMIT || "1000000000000"; // $1M
  const dailyBurnLimit = process.env.OPUSD_DAILY_BURN_LIMIT || "1000000000000"; // $1M
  
  console.log("⚙️  Configuring circuit breakers...");
  const tx1 = await opusd.setCircuitBreakers(dailyMintLimit, dailyBurnLimit);
  await tx1.wait();
  console.log("✅ Circuit breakers set:", {
    dailyMintLimit: `$${(Number(dailyMintLimit) / 1e6).toLocaleString()}`,
    dailyBurnLimit: `$${(Number(dailyBurnLimit) / 1e6).toLocaleString()}`
  });
  console.log("");

  // Save deployment data
  const deploymentData = {
    network: "unykorn-l1",
    chainId: 1337,
    deployer: deployer.address,
    timestamp: new Date().toISOString(),
    contracts: {
      OPUSD: {
        address: opusdAddress,
        constructorArgs: [adminAddress, complianceRegistryAddress, feeCollector]
      },
      ComplianceRegistry: {
        address: complianceRegistryAddress,
        note: process.env.COMPLIANCE_REGISTRY_ADDRESS ? "existing" : "newly deployed"
      }
    },
    configuration: {
      dailyMintLimit,
      dailyBurnLimit,
      redemptionFeeBps: await opusd.redemptionFeeBps()
    }
  };

  const deploymentDir = path.join(__dirname, "..", "deployments");
  if (!fs.existsSync(deploymentDir)) {
    fs.mkdirSync(deploymentDir, { recursive: true });
  }

  const filename = `opusd_deployment_${Date.now()}.json`;
  const filepath = path.join(deploymentDir, filename);
  fs.writeFileSync(filepath, JSON.stringify(deploymentData, null, 2));
  
  const latestPath = path.join(deploymentDir, "opusd_latest.json");
  fs.writeFileSync(latestPath, JSON.stringify(deploymentData, null, 2));

  console.log("💾 Deployment data saved to:", filepath);
  console.log("");

  // Deployment summary
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("🎉 OPUSD Deployment Complete!");
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("");
  console.log("📍 Contract Address:");
  console.log("   OPUSD:", opusdAddress);
  console.log("");
  console.log("🔍 View on Explorer:");
  console.log(`   https://scan.unykorn.org/address/${opusdAddress}`);
  console.log("");
  console.log("📝 Verification Command:");
  console.log(`   npx hardhat verify --network unykorn ${opusdAddress} "${adminAddress}" "${complianceRegistryAddress}" "${feeCollector}"`);
  console.log("");
  console.log("🚀 Next Steps:");
  console.log("");
  console.log("1. Update .env file:");
  console.log(`   OPUSD_ADDRESS=${opusdAddress}`);
  if (!process.env.COMPLIANCE_REGISTRY_ADDRESS) {
    console.log(`   COMPLIANCE_REGISTRY_ADDRESS=${complianceRegistryAddress}`);
  }
  console.log("");
  console.log("2. Set up custodian integration:");
  console.log("   - Fund custodian account");
  console.log("   - Configure deposit webhooks");
  console.log("   - Grant MINTER_ROLE to MintController");
  console.log("");
  console.log("3. Deploy VaultProofNFT for reserves attestation");
  console.log("");
  console.log("4. Deploy brand StableCredit tokens:");
  console.log("   npm run deploy:credits:vitamins");
  console.log("   npm run deploy:credits:cbd");
  console.log("   npm run deploy:credits:skincare");
  console.log("");
  console.log("5. Integrate with Shopify stores:");
  console.log("   - Install OPUSD payment plugin");
  console.log("   - Configure checkout webhooks");
  console.log("   - Test with small transaction");
  console.log("");
  console.log("═══════════════════════════════════════════════════════════════");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error("❌ Deployment failed:", error);
    process.exit(1);
  });
