import { task } from "hardhat/config";
import { ethers } from "ethers";

/**
 * Aave Integration Tasks
 * 
 * Operational commands for Aave liquidity integration:
 * - Configure Aave markets
 * - Borrow from external Aave pools
 * - Repay Aave loans
 * - Execute flash loans
 * - Withdraw supplied collateral from Aave
 * - Bridge liquidity between ULHS and Aave
 */

task("aave:config", "Configure Aave market parameters")
  .addParam("pool", "Aave Pool contract address")
  .addParam("incentives", "Aave Incentives Controller address")
  .addParam("oracle", "Aave Price Oracle address")
  .setAction(async ({ pool, incentives, oracle }, hre) => {
    const connector = await hre.ethers.getContract("AaveConnector");

    console.log("\n⚙️  Configuring Aave Market...\n");
    console.log("=".repeat(80));
    console.log(`Aave Pool: ${pool}`);
    console.log(`Incentives Controller: ${incentives}`);
    console.log(`Price Oracle: ${oracle}`);
    console.log("=".repeat(80));

    const tx = await connector.configureAaveMarket(pool, incentives, oracle);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Aave market configured successfully!");
    console.log("\n💡 ULHS can now borrow and supply to this Aave market");
  });

task("aave:borrow", "Borrow from external Aave market")
  .addParam("asset", "Asset address to borrow")
  .addParam("amount", "Amount to borrow")
  .addOptionalParam("mode", "Interest rate mode (1=stable, 2=variable)", "2")
  .setAction(async ({ asset, amount, mode }, hre) => {
    const connector = await hre.ethers.getContract("AaveConnector");

    console.log("\n💸 Borrowing from Aave...\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log(`Interest Rate Mode: ${mode === "1" ? "Stable" : "Variable"}`);
    console.log("=".repeat(80));

    const amountWei = ethers.parseUnits(amount, 6);

    const tx = await connector.borrowFromAave(asset, amountWei, mode);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Borrow from Aave successful!");
    console.log(`💰 ${amount} ${asset} borrowed from Aave`);
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);
  });

task("aave:repay", "Repay loan to external Aave market")
  .addParam("asset", "Asset address to repay")
  .addParam("amount", "Amount to repay (use 'max' for full repayment)")
  .addOptionalParam("mode", "Interest rate mode (1=stable, 2=variable)", "2")
  .setAction(async ({ asset, amount, mode }, hre) => {
    const connector = await hre.ethers.getContract("AaveConnector");
    const assetContract = await hre.ethers.getContractAt("IERC20", asset);

    console.log("\n💵 Repaying to Aave...\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log(`Interest Rate Mode: ${mode === "1" ? "Stable" : "Variable"}`);
    console.log("=".repeat(80));

    // Determine amount (handle 'max' case)
    let amountWei: bigint;
    if (amount.toLowerCase() === "max") {
      amountWei = ethers.MaxUint256;
      console.log(`\nRepaying full debt (max uint256)`);
    } else {
      amountWei = ethers.parseUnits(amount, 6);
    }

    // Check allowance
    const [signer] = await hre.ethers.getSigners();
    const allowance = await assetContract.allowance(signer.address, await connector.getAddress());
    if (allowance < amountWei && amountWei !== ethers.MaxUint256) {
      console.log("\n📝 Approving asset transfer...");
      const approveTx = await assetContract.approve(await connector.getAddress(), amountWei);
      await approveTx.wait();
      console.log("✅ Approval confirmed");
    }

    const tx = await connector.repayToAave(asset, amountWei, mode);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Repayment to Aave successful!");
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);
  });

task("aave:flash", "Execute flash loan from Aave")
  .addParam("assets", "Comma-separated list of asset addresses")
  .addParam("amounts", "Comma-separated list of amounts to borrow")
  .addOptionalParam("modes", "Comma-separated interest rate modes (0=no debt, 1=stable, 2=variable)", "0")
  .addOptionalParam("params", "Additional parameters (hex encoded)", "0x")
  .setAction(async ({ assets, amounts, modes, params }, hre) => {
    const connector = await hre.ethers.getContract("AaveConnector");

    const assetArray = assets.split(",").map((a: string) => a.trim());
    const amountArray = amounts.split(",").map((a: string) => ethers.parseUnits(a.trim(), 6));
    const modeArray = modes.split(",").map((m: string) => parseInt(m.trim()));

    console.log("\n⚡ Executing Aave Flash Loan...\n");
    console.log("=".repeat(80));
    console.log(`Assets: ${assetArray.join(", ")}`);
    console.log(`Amounts: ${amounts}`);
    console.log(`Modes: ${modeArray.join(", ")}`);
    console.log("=".repeat(80));

    const tx = await connector.executeFlashLoan(
      assetArray,
      amountArray,
      modeArray,
      params
    );
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Flash loan executed successfully!");
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);
  });

task("aave:withdraw", "Withdraw supplied collateral from Aave")
  .addParam("asset", "Asset address to withdraw")
  .addParam("amount", "Amount to withdraw (use 'max' for full withdrawal)")
  .addOptionalParam("to", "Recipient address (optional)")
  .setAction(async ({ asset, amount, to }, hre) => {
    const [signer] = await hre.ethers.getSigners();
    const connector = await hre.ethers.getContract("AaveConnector");

    console.log("\n💵 Withdrawing from Aave...\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log(`Recipient: ${to || signer.address}`);
    console.log("=".repeat(80));

    // Determine amount (handle 'max' case)
    let amountWei: bigint;
    if (amount.toLowerCase() === "max") {
      amountWei = ethers.MaxUint256;
      console.log(`\nWithdrawing full balance (max uint256)`);
    } else {
      amountWei = ethers.parseUnits(amount, 6);
    }

    const recipient = to || signer.address;

    const tx = await connector.withdrawFromAave(asset, amountWei, recipient);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    const receipt = await tx.wait();
    
    console.log("✅ Withdrawal from Aave successful!");
    console.log(`💰 ${amount} ${asset} withdrawn to ${recipient}`);
    console.log(`Gas used: ${receipt?.gasUsed.toString()}`);
  });

task("aave:market-info", "View Aave market configuration")
  .setAction(async (_, hre) => {
    const connector = await hre.ethers.getContract("AaveConnector");

    console.log("\n📊 Aave Market Configuration\n");
    console.log("=".repeat(80));

    try {
      const marketConfig = await connector.getAaveMarketConfig();
      
      console.log(`Pool Address: ${marketConfig.poolAddress}`);
      console.log(`Incentives Controller: ${marketConfig.incentivesController}`);
      console.log(`Price Oracle: ${marketConfig.priceOracle}`);
      console.log(`Active: ${marketConfig.isActive ? "✅" : "❌"}`);

    } catch (error: any) {
      console.log("⚠️  Error fetching market config:", error.message);
    }

    console.log("=".repeat(80));
  });

task("aave:bridge-push", "Push liquidity from ULHS to Aave")
  .addParam("asset", "Asset address")
  .addParam("amount", "Amount to supply to Aave")
  .setAction(async ({ asset, amount }, hre) => {
    const bridge = await hre.ethers.getContract("AaveCrossLiquidityBridge");

    console.log("\n🌉 Pushing Liquidity to Aave...\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log("=".repeat(80));

    const amountWei = ethers.parseUnits(amount, 6);

    const tx = await bridge.supplyToAave(asset, amountWei);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Liquidity pushed to Aave successfully!");
    console.log(`💰 ${amount} ${asset} supplied to Aave market`);
  });

task("aave:bridge-pull", "Pull liquidity from Aave to ULHS")
  .addParam("asset", "Asset address")
  .addParam("amount", "Amount to borrow from Aave")
  .setAction(async ({ asset, amount }, hre) => {
    const bridge = await hre.ethers.getContract("AaveCrossLiquidityBridge");

    console.log("\n🌉 Pulling Liquidity from Aave...\n");
    console.log("=".repeat(80));
    console.log(`Asset: ${asset}`);
    console.log(`Amount: ${amount}`);
    console.log("=".repeat(80));

    const amountWei = ethers.parseUnits(amount, 6);

    const tx = await bridge.borrowFromAave(asset, amountWei);
    console.log(`\nTransaction submitted: ${tx.hash}`);
    console.log("Waiting for confirmation...");
    
    await tx.wait();
    
    console.log("✅ Liquidity pulled from Aave successfully!");
    console.log(`💰 ${amount} ${asset} borrowed from Aave into ULHS`);
  });

task("aave:bridge-status", "View liquidity bridge status")
  .setAction(async (_, hre) => {
    const bridge = await hre.ethers.getContract("AaveCrossLiquidityBridge");

    console.log("\n🌉 Liquidity Bridge Status\n");
    console.log("=".repeat(80));

    try {
      const status = await bridge.getBridgeStatus();
      
      console.log(`Total Supplied to Aave: ${ethers.formatUnits(status.totalSupplied, 6)} USDC`);
      console.log(`Total Borrowed from Aave: ${ethers.formatUnits(status.totalBorrowed, 6)} USDC`);
      console.log(`Net Position: ${ethers.formatUnits(status.netPosition, 6)} USDC`);
      console.log(`Bridge Active: ${status.isActive ? "✅" : "❌"}`);

    } catch (error: any) {
      console.log("⚠️  Error fetching bridge status:", error.message);
    }

    console.log("=".repeat(80));
  });
