const hre = require("hardhat");

async function main() {
  console.log("========================================");
  console.log("    UNYKORN GENESIS DEPLOYMENT         ");
  console.log("========================================\n");

  const [deployer] = await hre.ethers.getSigners();
  console.log("Deploying from:", deployer.address);
  console.log("Chain ID:", (await hre.ethers.provider.getNetwork()).chainId);
  console.log("");

  // Four chromosomes - deterministic DNA
  const chrA = "0x673763713147544e306c507533645935564c4236596d477a5061635979307853";
  const chrB = "0x617858615177794b744c3949714758485968714e6a4c51494853613230777862";
  const chrC = "0x7844496d4e767853694d7435614d736136566d41623478625364777366726c64";
  const chrD = "0x6d51386c6a64454933356b52553174494d4a66413449344f7a76426170686d61";

  console.log("Deploying UnykornGenesisDNA...");
  const DNA = await hre.ethers.getContractFactory("UnykornGenesisDNA");
  const dna = await DNA.deploy(chrA, chrB, chrC, chrD);
  await dna.waitForDeployment();
  const dnaAddress = await dna.getAddress();
  console.log("✓ DNA contract deployed:", dnaAddress);
  console.log("");

  console.log("Deploying UnykornGenesisFlag...");
  const Flag = await hre.ethers.getContractFactory("UnykornGenesisFlag");
  const flag = await Flag.deploy(dnaAddress);
  await flag.waitForDeployment();
  const flagAddress = await flag.getAddress();
  console.log("✓ Genesis Flag contract deployed:", flagAddress);
  console.log("");

  console.log("========================================");
  console.log("    UNYKORN GENESIS COMPLETE           ");
  console.log("========================================\n");
  console.log("DNA Contract:", dnaAddress);
  console.log("Flag Contract:", flagAddress);
  console.log("Genesis NFT #0 minted to:", deployer.address);
  console.log("");
  console.log("🔍 Verify on explorer:");
  console.log(`   https://scan.unykorn.org/address/${dnaAddress}`);
  console.log(`   https://scan.unykorn.org/address/${flagAddress}`);
  console.log("");
  console.log("⚠️  NOW RETIRE THE GENESIS DEPLOYER:");
  console.log("1. Delete genesis_private_key.txt");
  console.log("2. Delete genesis_mnemonic.txt");
  console.log("3. Remove GENESIS_PRIVATE_KEY from .env");
  console.log("4. Remove key from MetaMask");
  console.log("5. Store USB in secure location");
  console.log("6. NEVER use this wallet again");
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
