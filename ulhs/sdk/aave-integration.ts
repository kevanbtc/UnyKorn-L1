/**
 * @file aave-integration.ts
 * @description Aave integration SDK for ULHS protocol
 * @version 1.0.0
 */

import { ethers } from 'ethers';

export interface AaveIntegrationConfig {
  aaveAdapterAddress: string;
  hubCreditOracleAddress: string;
  aaveLiquidityBridgeAddress: string;
  provider: ethers.Provider;
  signer?: ethers.Signer;
}

export interface AaveReserveData {
  totalCollateral: bigint;
  totalDebt: bigint;
  availableBorrows: bigint;
  liquidationThreshold: bigint;
  ltv: bigint;
  healthFactor: bigint;
}

export interface BridgeData {
  totalPushedToAave: bigint;
  totalPulledFromAave: bigint;
  currentAaveBalance: bigint;
  lastOperationTimestamp: bigint;
}

export interface CreditData {
  totalCreditAllocated: bigint;
  totalCreditUtilized: bigint;
  totalLiquidityAvailable: bigint;
  lastUpdateTimestamp: bigint;
  isActive: boolean;
}

export class AaveIntegration {
  private aaveAdapter: ethers.Contract;
  private creditOracle: ethers.Contract;
  private liquidityBridge: ethers.Contract;
  private config: AaveIntegrationConfig;

  constructor(config: AaveIntegrationConfig) {
    this.config = config;

    // AaveAdapter ABI (minimal for SDK)
    const aaveAdapterAbi = [
      'function supply(address asset, uint256 amount, address onBehalfOf, uint16 referralCode)',
      'function withdraw(address asset, uint256 amount, address to) returns (uint256)',
      'function borrow(address asset, uint256 amount, uint256 interestRateMode, uint16 referralCode, address onBehalfOf)',
      'function repay(address asset, uint256 amount, uint256 interestRateMode, address onBehalfOf) returns (uint256)',
      'function getReserveData(address asset) view returns (tuple(uint256 totalCollateral, uint256 totalDebt, uint256 availableBorrows, uint256 liquidationThreshold, uint256 ltv, uint256 healthFactor))',
      'function getUserAccountData(address user) view returns (uint256 totalCollateral, uint256 totalDebt, uint256 availableBorrows, uint256 liquidationThreshold, uint256 ltv, uint256 healthFactor)',
      'function setUserSpoke(address spoke)',
      'function getUserSpoke(address user) view returns (address)',
    ];

    // HubCreditOracle ABI
    const creditOracleAbi = [
      'function getCreditAvailable(address hub, address spoke) view returns (uint256)',
      'function getHubUtilizationRate(address hub) view returns (uint256)',
      'function getSpokeUtilizationRate(address hub, address spoke) view returns (uint256)',
      'function getTotalLiquidity() view returns (uint256)',
      'function getTotalCreditAllocated() view returns (uint256)',
      'function getTotalCreditUtilized() view returns (uint256)',
      'function getAssetPrice(address asset) view returns (uint256)',
    ];

    // AaveCrossLiquidityBridge ABI
    const bridgeAbi = [
      'function pushLiquidity(address asset, uint256 amount)',
      'function pullLiquidity(address asset, uint256 amount)',
      'function executeArbitrage(address asset, uint256 amount, address receiver, bytes receiverData)',
      'function getBridgeStatus(address asset) view returns (tuple(uint256 totalPushedToAave, uint256 totalPulledFromAave, uint256 currentAaveBalance, uint256 lastOperationTimestamp))',
      'function getNetBridgePosition(address asset) view returns (int256)',
    ];

    this.aaveAdapter = new ethers.Contract(
      config.aaveAdapterAddress,
      aaveAdapterAbi,
      config.signer || config.provider
    );

    this.creditOracle = new ethers.Contract(
      config.hubCreditOracleAddress,
      creditOracleAbi,
      config.provider
    );

    this.liquidityBridge = new ethers.Contract(
      config.aaveLiquidityBridgeAddress,
      bridgeAbi,
      config.signer || config.provider
    );
  }

  /**
   * Supply assets to ULHS via Aave interface
   */
  async supply(
    asset: string,
    amount: bigint,
    onBehalfOf?: string,
    referralCode: number = 0
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for supply operation');
    }

    const recipient = onBehalfOf || await this.config.signer.getAddress();
    return this.aaveAdapter.supply(asset, amount, recipient, referralCode);
  }

  /**
   * Withdraw assets from ULHS via Aave interface
   */
  async withdraw(
    asset: string,
    amount: bigint,
    to?: string
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for withdraw operation');
    }

    const recipient = to || await this.config.signer.getAddress();
    return this.aaveAdapter.withdraw(asset, amount, recipient);
  }

  /**
   * Borrow assets from ULHS via Aave interface
   */
  async borrow(
    asset: string,
    amount: bigint,
    interestRateMode: number = 2, // 2 = Variable rate
    onBehalfOf?: string,
    referralCode: number = 0
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for borrow operation');
    }

    const recipient = onBehalfOf || await this.config.signer.getAddress();
    return this.aaveAdapter.borrow(asset, amount, interestRateMode, referralCode, recipient);
  }

  /**
   * Repay borrowed assets to ULHS via Aave interface
   */
  async repay(
    asset: string,
    amount: bigint,
    interestRateMode: number = 2,
    onBehalfOf?: string
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for repay operation');
    }

    const recipient = onBehalfOf || await this.config.signer.getAddress();
    return this.aaveAdapter.repay(asset, amount, interestRateMode, recipient);
  }

  /**
   * Get reserve data in Aave-compatible format
   */
  async getReserveData(asset: string): Promise<AaveReserveData> {
    const data = await this.aaveAdapter.getReserveData(asset);
    return {
      totalCollateral: data[0],
      totalDebt: data[1],
      availableBorrows: data[2],
      liquidationThreshold: data[3],
      ltv: data[4],
      healthFactor: data[5],
    };
  }

  /**
   * Get user account data in Aave-compatible format
   */
  async getUserAccountData(user: string): Promise<AaveReserveData> {
    const data = await this.aaveAdapter.getUserAccountData(user);
    return {
      totalCollateral: data[0],
      totalDebt: data[1],
      availableBorrows: data[2],
      liquidationThreshold: data[3],
      ltv: data[4],
      healthFactor: data[5],
    };
  }

  /**
   * Set user's preferred spoke (PERMISSIONED vs PERMISSIONLESS)
   */
  async setUserSpoke(spokeAddress: string): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for setUserSpoke operation');
    }

    return this.aaveAdapter.setUserSpoke(spokeAddress);
  }

  /**
   * Get user's current spoke preference
   */
  async getUserSpoke(user: string): Promise<string> {
    return this.aaveAdapter.getUserSpoke(user);
  }

  /**
   * Get available credit for spoke
   */
  async getCreditAvailable(hub: string, spoke: string): Promise<bigint> {
    return this.creditOracle.getCreditAvailable(hub, spoke);
  }

  /**
   * Get Hub utilization rate (basis points)
   */
  async getHubUtilizationRate(hub: string): Promise<number> {
    const rate = await this.creditOracle.getHubUtilizationRate(hub);
    return Number(rate);
  }

  /**
   * Get Spoke utilization rate (basis points)
   */
  async getSpokeUtilizationRate(hub: string, spoke: string): Promise<number> {
    const rate = await this.creditOracle.getSpokeUtilizationRate(hub, spoke);
    return Number(rate);
  }

  /**
   * Get total liquidity across all Hubs
   */
  async getTotalLiquidity(): Promise<bigint> {
    return this.creditOracle.getTotalLiquidity();
  }

  /**
   * Get total credit allocated
   */
  async getTotalCreditAllocated(): Promise<bigint> {
    return this.creditOracle.getTotalCreditAllocated();
  }

  /**
   * Get total credit utilized
   */
  async getTotalCreditUtilized(): Promise<bigint> {
    return this.creditOracle.getTotalCreditUtilized();
  }

  /**
   * Get asset price from Aave oracle (USD, 8 decimals)
   */
  async getAssetPrice(asset: string): Promise<bigint> {
    return this.creditOracle.getAssetPrice(asset);
  }

  /**
   * Push liquidity from ULHS to Aave
   */
  async pushLiquidity(
    asset: string,
    amount: bigint
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for pushLiquidity operation');
    }

    return this.liquidityBridge.pushLiquidity(asset, amount);
  }

  /**
   * Pull liquidity from Aave to ULHS
   */
  async pullLiquidity(
    asset: string,
    amount: bigint
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for pullLiquidity operation');
    }

    return this.liquidityBridge.pullLiquidity(asset, amount);
  }

  /**
   * Execute arbitrage via flash loan
   */
  async executeArbitrage(
    asset: string,
    amount: bigint,
    receiver: string,
    receiverData: string = '0x'
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for executeArbitrage operation');
    }

    return this.liquidityBridge.executeArbitrage(asset, amount, receiver, receiverData);
  }

  /**
   * Get bridge status for asset
   */
  async getBridgeStatus(asset: string): Promise<BridgeData> {
    const data = await this.liquidityBridge.getBridgeStatus(asset);
    return {
      totalPushedToAave: data[0],
      totalPulledFromAave: data[1],
      currentAaveBalance: data[2],
      lastOperationTimestamp: data[3],
    };
  }

  /**
   * Get net bridge position (positive = net push, negative = net pull)
   */
  async getNetBridgePosition(asset: string): Promise<bigint> {
    return this.liquidityBridge.getNetBridgePosition(asset);
  }

  /**
   * Calculate health factor for user
   */
  calculateHealthFactor(totalCollateral: bigint, totalDebt: bigint, liquidationThreshold: bigint): number {
    if (totalDebt === 0n) return Infinity;
    const healthFactor = (totalCollateral * liquidationThreshold) / (totalDebt * 10000n);
    return Number(healthFactor) / 100;
  }

  /**
   * Check if position is at risk of liquidation
   */
  async isAtRisk(user: string, threshold: number = 1.5): Promise<boolean> {
    const accountData = await this.getUserAccountData(user);
    const healthFactor = this.calculateHealthFactor(
      accountData.totalCollateral,
      accountData.totalDebt,
      accountData.liquidationThreshold
    );
    return healthFactor < threshold;
  }
}

export default AaveIntegration;
