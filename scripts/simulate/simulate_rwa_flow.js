const hre = require("hardhat");

async function main() {
  console.log("\n╔════════════════════════════════════════════╗");
  console.log("║   UNYKORN RWA FLOW SIMULATION             ║");
  console.log("╚════════════════════════════════════════════╝\n");

  const [deployer, investor, treasury] = await hre.ethers.getSigners();
  console.log("Deployer:", deployer.address);
  console.log("Investor:", investor.address);
  console.log("Treasury:", treasury.address);
  console.log();

  // Load deployed contracts
  const chainId = (await hre.ethers.provider.getNetwork()).chainId;
  console.log(`Loading contracts from network (Chain ID: ${chainId})...`);

  // For simulation, you can deploy contracts or load from deployments manifest
  // This example assumes contracts are already deployed

  try {
    const SystemConfig = await hre.ethers.getContractFactory("SystemConfig");
    const ComplianceRegistry = await hre.ethers.getContractFactory("ComplianceRegistry");
    const VaultProofNFT = await hre.ethers.getContractFactory("VaultProofNFT");
    const CollateralManager = await hre.ethers.getContractFactory("CollateralManager");
    const UnyUSDStablecoin = await hre.ethers.getContractFactory("UnyUSDStablecoin");

    // Deploy minimal ecosystem for simulation
    console.log("\n[1/7] Deploying ComplianceRegistry...");
    const compliance = await ComplianceRegistry.deploy(deployer.address);
    await compliance.waitForDeployment();
    console.log("✓ ComplianceRegistry:", await compliance.getAddress());

    console.log("\n[2/7] Deploying VaultProofNFT...");
    const vaultNFT = await VaultProofNFT.deploy(deployer.address, await compliance.getAddress());
    await vaultNFT.waitForDeployment();
    console.log("✓ VaultProofNFT:", await vaultNFT.getAddress());

    console.log("\n[3/7] Deploying UnyUSDStablecoin...");
    const stablecoin = await UnyUSDStablecoin.deploy(deployer.address, treasury.address);
    await stablecoin.waitForDeployment();
    console.log("✓ UnyUSDStablecoin:", await stablecoin.getAddress());

    console.log("\n[4/7] Deploying CollateralManager...");
    const collateral = await CollateralManager.deploy(
      deployer.address,
      await vaultNFT.getAddress(),
      await compliance.getAddress(),
      await stablecoin.getAddress(),
      treasury.address
    );
    await collateral.waitForDeployment();
    console.log("✓ CollateralManager:", await collateral.getAddress());

    // Grant MINTER_ROLE
    console.log("\n[5/7] Configuring roles...");
    const MINTER_ROLE = hre.ethers.keccak256(hre.ethers.toUtf8Bytes("MINTER_ROLE"));
    const tx1 = await stablecoin.grantRole(MINTER_ROLE, await collateral.getAddress());
    await tx1.wait();
    console.log("✓ Granted MINTER_ROLE to CollateralManager");

    // Setup investor compliance
    console.log("\n[6/7] Setting up investor compliance...");
    const expiry = Math.floor(Date.now() / 1000) + 365 * 24 * 60 * 60; // 1 year
    const tx2 = await compliance.updateProfile(
      investor.address,
      true, // hasKYC
      true, // accreditedInvestor
      expiry,
      "US"
    );
    await tx2.wait();
    console.log("✓ Investor profile created (KYC: ✓, Accredited: ✓, Jurisdiction: US)");

    // Set compliance registry in stablecoin
    console.log("\n[7/7] Linking compliance to stablecoin...");
    const tx3 = await stablecoin.setComplianceRegistry(await compliance.getAddress());
    await tx3.wait();
    console.log("✓ ComplianceRegistry linked to UnyUSDStablecoin");

    console.log("\n\n═══════════════════════════════════════════");
    console.log("           RWA FLOW SIMULATION             ");
    console.log("═══════════════════════════════════════════\n");

    // STEP 1: Mint RWA NFT
    console.log("STEP 1: Minting RWA NFT (Real Estate Asset)");
    console.log("────────────────────────────────────────────");
    const proofCID = hre.ethers.keccak256(hre.ethers.toUtf8Bytes("ipfs://QmRealEstateProof"));
    const valuationUSD = hre.ethers.parseEther("1000000"); // $1M property
    
    const mintTx = await vaultNFT.mintAsset(investor.address, proofCID, valuationUSD, "US");
    const mintReceipt = await mintTx.wait();
    const mintGas = mintReceipt.gasUsed;

    console.log(`  Asset Owner: ${investor.address}`);
    console.log(`  Valuation:   $${hre.ethers.formatEther(valuationUSD)}`);
    console.log(`  Jurisdiction: US`);
    console.log(`  Token ID:    0`);
    console.log(`  Gas Used:    ${mintGas.toString()}`);
    console.log("✓ NFT Minted\n");

    // STEP 2: Lock asset in CollateralManager
    console.log("STEP 2: Locking RWA Asset as Collateral");
    console.log("────────────────────────────────────────────");
    const approveTx = await vaultNFT.connect(investor).approve(await collateral.getAddress(), 0);
    await approveTx.wait();

    const lockTx = await collateral.connect(investor).lockAsset(0);
    const lockReceipt = await lockTx.wait();
    const lockGas = lockReceipt.gasUsed;

    console.log(`  Token ID:    0`);
    console.log(`  Collateral:  $${hre.ethers.formatEther(valuationUSD)}`);
    console.log(`  Gas Used:    ${lockGas.toString()}`);
    console.log("✓ Asset Locked\n");

    // STEP 3: Borrow UnyUSD
    console.log("STEP 3: Borrowing UnyUSD Stablecoin");
    console.log("────────────────────────────────────────────");
    const borrowAmount = hre.ethers.parseEther("800000"); // 80% LTV
    
    const borrowTx = await collateral.connect(investor).borrow(0, borrowAmount);
    const borrowReceipt = await borrowTx.wait();
    const borrowGas = borrowReceipt.gasUsed;

    const balance = await stablecoin.balanceOf(investor.address);
    console.log(`  Borrow Amount: $${hre.ethers.formatEther(borrowAmount)}`);
    console.log(`  LTV Ratio:     80%`);
    console.log(`  Balance:       ${hre.ethers.formatEther(balance)} UnyUSD`);
    console.log(`  Gas Used:      ${borrowGas.toString()}`);
    console.log("✓ UnyUSD Borrowed\n");

    // STEP 4: Use stablecoin (transfer to another address)
    console.log("STEP 4: Using UnyUSD for Business Operations");
    console.log("────────────────────────────────────────────");
    const businessExpense = hre.ethers.parseEther("200000");
    
    const transferTx = await stablecoin.connect(investor).transfer(treasury.address, businessExpense);
    const transferReceipt = await transferTx.wait();
    const transferGas = transferReceipt.gasUsed;

    const newBalance = await stablecoin.balanceOf(investor.address);
    console.log(`  Transfer Amount: $${hre.ethers.formatEther(businessExpense)}`);
    console.log(`  Recipient:       ${treasury.address}`);
    console.log(`  Remaining:       ${hre.ethers.formatEther(newBalance)} UnyUSD`);
    console.log(`  Gas Used:        ${transferGas.toString()}`);
    console.log("✓ Stablecoin Transferred\n");

    // STEP 5: Repay debt
    console.log("STEP 5: Repaying Debt");
    console.log("────────────────────────────────────────────");
    const repayAmount = hre.ethers.parseEther("800000");
    
    const approveTx2 = await stablecoin.connect(investor).approve(await collateral.getAddress(), repayAmount);
    await approveTx2.wait();

    const repayTx = await collateral.connect(investor).repay(0, repayAmount);
    const repayReceipt = await repayTx.wait();
    const repayGas = repayReceipt.gasUsed;

    const vault = await collateral.vaults(0);
    console.log(`  Repay Amount: $${hre.ethers.formatEther(repayAmount)}`);
    console.log(`  Remaining Debt: $${hre.ethers.formatEther(vault.debt)}`);
    console.log(`  Gas Used:     ${repayGas.toString()}`);
    console.log("✓ Debt Repaid\n");

    // STEP 6: Unlock and redeem NFT
    console.log("STEP 6: Unlocking RWA Asset");
    console.log("────────────────────────────────────────────");
    const unlockTx = await collateral.connect(investor).unlock(0);
    const unlockReceipt = await unlockTx.wait();
    const unlockGas = unlockReceipt.gasUsed;

    const nftOwner = await vaultNFT.ownerOf(0);
    console.log(`  Token ID:    0`);
    console.log(`  New Owner:   ${nftOwner}`);
    console.log(`  Gas Used:    ${unlockGas.toString()}`);
    console.log("✓ Asset Unlocked and Returned\n");

    // STEP 7: Gas Analytics
    console.log("\n═══════════════════════════════════════════");
    console.log("           GAS ANALYTICS                   ");
    console.log("═══════════════════════════════════════════\n");

    const totalGas = mintGas + lockGas + borrowGas + transferGas + repayGas + unlockGas;
    console.log(`  Mint NFT:         ${mintGas.toString().padStart(10)} gas`);
    console.log(`  Lock Asset:       ${lockGas.toString().padStart(10)} gas`);
    console.log(`  Borrow UnyUSD:    ${borrowGas.toString().padStart(10)} gas`);
    console.log(`  Transfer UnyUSD:  ${transferGas.toString().padStart(10)} gas`);
    console.log(`  Repay Debt:       ${repayGas.toString().padStart(10)} gas`);
    console.log(`  Unlock Asset:     ${unlockGas.toString().padStart(10)} gas`);
    console.log(`  ─────────────────────────────────────────`);
    console.log(`  TOTAL:            ${totalGas.toString().padStart(10)} gas`);

    // Estimate cost (assuming 20 gwei gas price)
    const gasPrice = hre.ethers.parseUnits("20", "gwei");
    const totalCostWei = totalGas * gasPrice;
    const totalCostEth = hre.ethers.formatEther(totalCostWei);
    console.log(`\n  Estimated Cost (20 gwei): ${totalCostEth} ETH`);

    console.log("\n✓ RWA FLOW SIMULATION COMPLETE\n");

  } catch (error) {
    console.error("\n❌ Simulation failed:");
    console.error(error);
    process.exit(1);
  }
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
