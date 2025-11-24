const hre = require("hardhat");
const fs = require("fs");
const path = require("path");

/**
 * Brand Configuration
 */
const BRANDS = {
  vitamins: {
    name: "Optima Vitamins Store Credit",
    symbol: "OPVIT-CRED",
    brandName: "Optima Vitamins",
    website: "https://optimavitamins.us",
    priority: "high",
    phase: 1
  },
  cbd: {
    name: "Optima CBD Store Credit",
    symbol: "OPCBD-CRED",
    brandName: "Optima CBD",
    website: "https://optimacbd.us",
    priority: "high",
    phase: 1,
    specialRestrictions: "age-and-region" // CBD compliance
  },
  skincare: {
    name: "Optima SkinCare Store Credit",
    symbol: "OPSKIN-CRED",
    brandName: "Optima SkinCare",
    website: "https://optimaskincare.us",
    priority: "high",
    phase: 1
  },
  manufacturing: {
    name: "Optima Manufacturing B2B Credit",
    symbol: "OPMAN-CRED",
    brandName: "Optima Manufacturing",
    website: "https://optimamanufacturings.com",
    priority: "medium",
    phase: 2,
    type: "b2b"
  },
  honey: {
    name: "Optima Honey Store Credit",
    symbol: "OPHNY-CRED",
    brandName: "Optima Honey",
    website: "https://optimahoney.com",
    priority: "low",
    phase: 4
  },
  pets: {
    name: "Optima Pets Store Credit",
    symbol: "OPPET-CRED",
    brandName: "Optima Pets",
    website: "https://optimapets.com",
    priority: "low",
    phase: 4
  },
  chocolate: {
    name: "Optima Chocolate Store Credit",
    symbol: "OPCHO-CRED",
    brandName: "Optima Chocolate",
    website: "https://optimachocolate.com",
    priority: "low",
    phase: 4
  },
  hdi: {
    name: "HDI-2500 Store Credit",
    symbol: "HDI-CRED",
    brandName: "HDI-2500",
    website: "https://hdi2500.com",
    priority: "low",
    phase: 4
  }
};

/**
 * Deploy Brand StableCredit Token
 */
async function deployBrandCredit(brandKey) {
  const brand = BRANDS[brandKey];
  if (!brand) {
    throw new Error(`Unknown brand: ${brandKey}`);
  }

  console.log(`\n🏷️  Deploying ${brand.brandName} StableCredit Token...`);
  console.log(`   Symbol: ${brand.symbol}`);
  console.log(`   Priority: ${brand.priority.toUpperCase()}`);
  console.log(`   Phase: ${brand.phase}`);

  const [deployer] = await hre.ethers.getSigners();
  const adminAddress = process.env.ADMIN_ADDRESS || deployer.address;
  const parentCompany = process.env.OPTIMA_HOLDINGS_ADDRESS || deployer.address;

  const StableCredit = await hre.ethers.getContractFactory("StableCredit");
  const stableCredit = await StableCredit.deploy(
    brand.name,
    brand.symbol,
    brand.brandName,
    brand.website,
    adminAddress,
    parentCompany
  );
  await stableCredit.waitForDeployment();
  const address = await stableCredit.getAddress();

  console.log(`✅ ${brand.symbol} deployed to: ${address}`);

  // Configure OPUSD conversion if OPUSD is deployed
  const opusdAddress = process.env.OPUSD_ADDRESS;
  if (opusdAddress && opusdAddress !== "0x0000000000000000000000000000000000000000") {
    console.log(`   Configuring OPUSD conversion...`);
    const conversionFeeBps = process.env.CREDIT_CONVERSION_FEE_BPS || 200; // 2%
    const tx = await stableCredit.setOPUSDConversion(opusdAddress, true, conversionFeeBps);
    await tx.wait();
    console.log(`   ✅ OPUSD conversion enabled (${conversionFeeBps / 100}% fee)`);
  }

  return {
    brand: brandKey,
    brandName: brand.brandName,
    symbol: brand.symbol,
    address: address,
    constructorArgs: [brand.name, brand.symbol, brand.brandName, brand.website, adminAddress, parentCompany]
  };
}

/**
 * Main deployment script
 */
async function main() {
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("🏷️  Deploying Brand StableCredit Tokens");
  console.log("═══════════════════════════════════════════════════════════════");

  const [deployer] = await hre.ethers.getSigners();
  console.log("\nDeploying with account:", deployer.address);
  
  const balance = await hre.ethers.provider.getBalance(deployer.address);
  console.log("Account balance:", hre.ethers.formatEther(balance), "ETH");

  // Get brand from command line argument or default to vitamins
  const args = process.argv.slice(2);
  const brandIndex = args.indexOf("--brand");
  const brandKey = brandIndex !== -1 ? args[brandIndex + 1] : "vitamins";

  if (!BRANDS[brandKey]) {
    console.error(`\n❌ Unknown brand: ${brandKey}`);
    console.log("\nAvailable brands:");
    Object.keys(BRANDS).forEach(key => {
      console.log(`   - ${key}: ${BRANDS[key].brandName} (${BRANDS[key].symbol})`);
    });
    process.exit(1);
  }

  // Deploy the brand token
  const deployment = await deployBrandCredit(brandKey);

  // Save deployment data
  const deploymentData = {
    network: "unykorn-l1",
    chainId: 1337,
    deployer: deployer.address,
    timestamp: new Date().toISOString(),
    contract: deployment
  };

  const deploymentDir = path.join(__dirname, "..", "deployments");
  if (!fs.existsSync(deploymentDir)) {
    fs.mkdirSync(deploymentDir, { recursive: true });
  }

  const filename = `${brandKey}_credit_${Date.now()}.json`;
  const filepath = path.join(deploymentDir, filename);
  fs.writeFileSync(filepath, JSON.stringify(deploymentData, null, 2));

  console.log(`\n💾 Deployment data saved to: ${filename}`);

  // Summary
  console.log("\n═══════════════════════════════════════════════════════════════");
  console.log(`🎉 ${deployment.brandName} StableCredit Deployed!`);
  console.log("═══════════════════════════════════════════════════════════════");
  console.log("\n📍 Contract Address:");
  console.log(`   ${deployment.symbol}: ${deployment.address}`);
  console.log("\n🔍 View on Explorer:");
  console.log(`   https://scan.unykorn.org/address/${deployment.address}`);
  console.log("\n📝 Verification Command:");
  const args_string = deployment.constructorArgs.map(arg => `"${arg}"`).join(" ");
  console.log(`   npx hardhat verify --network unykorn ${deployment.address} ${args_string}`);
  
  console.log("\n🚀 Next Steps:");
  console.log(`\n1. Update .env file:`);
  console.log(`   ${deployment.symbol.replace(/-/g, "_")}_ADDRESS=${deployment.address}`);
  console.log(`\n2. Configure loyalty program:`);
  console.log(`   - Set issuance rate (e.g., 5% back on purchases)`);
  console.log(`   - Add customers to allow-list`);
  console.log(`   - Test issuance with small amount`);
  console.log(`\n3. Integrate with ${deployment.brandName} Shopify:`);
  console.log(`   - Configure loyalty webhook`);
  console.log(`   - Test credit issuance on purchase`);
  console.log(`   - Test redemption flow`);

  if (BRANDS[brandKey].specialRestrictions === "age-and-region") {
    console.log(`\n⚠️  CBD COMPLIANCE:`);
    console.log(`   - Configure age verification (21+ required)`);
    console.log(`   - Set region restrictions (check state laws)`);
    console.log(`   - Block restricted states: ${process.env.CBD_RESTRICTED_STATES || "ID,IA,SD"}`);
  }

  console.log("\n═══════════════════════════════════════════════════════════════");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error("\n❌ Deployment failed:", error);
    process.exit(1);
  });
