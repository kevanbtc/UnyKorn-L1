/**
 * @file xrpl-integration.ts
 * @description XRPL Gateway integration SDK for ULHS protocol
 * @version 1.0.0
 */

import { ethers } from 'ethers';

export interface XRPLIntegrationConfig {
  xrplGatewayAddress: string;
  provider: ethers.Provider;
  signer?: ethers.Signer;
}

export interface XRPLAccountData {
  xrplAddress: string;
  evmAddress: string;
  isRegistered: boolean;
  totalMinted: bigint;
  totalBurned: bigint;
  lastActivityTimestamp: bigint;
}

export interface TrustlineData {
  asset: string;
  balance: bigint;
  limit: bigint;
  isActive: boolean;
}

export interface ProofOfFundsData {
  xrplTxHash: string;
  amount: bigint;
  asset: string;
  submittedAt: bigint;
  verified: boolean;
}

export class XRPLIntegration {
  private xrplGateway: ethers.Contract;
  private config: XRPLIntegrationConfig;

  constructor(config: XRPLIntegrationConfig) {
    this.config = config;

    // XRPLGateway ABI
    const xrplGatewayAbi = [
      'function registerXRPLAccount(string xrplAddress)',
      'function mint(address asset, uint256 amount, string xrplTxHash, bytes proof)',
      'function burn(address asset, uint256 amount, string xrplDestination)',
      'function getAccountData(address evmAddress) view returns (tuple(string xrplAddress, address evmAddress, bool isRegistered, uint256 totalMinted, uint256 totalBurned, uint256 lastActivityTimestamp))',
      'function getXRPLAccount(address evmAddress) view returns (string)',
      'function getEVMAccount(string xrplAddress) view returns (address)',
      'function getTrustlineBalance(address evmAddress, address asset) view returns (uint256)',
      'function verifyProof(string xrplTxHash, bytes proof) view returns (bool)',
      'function isRegistered(address evmAddress) view returns (bool)',
      'function getMintHistory(address evmAddress, address asset) view returns (uint256[] amounts, uint256[] timestamps)',
      'function getBurnHistory(address evmAddress, address asset) view returns (uint256[] amounts, uint256[] timestamps)',
    ];

    this.xrplGateway = new ethers.Contract(
      config.xrplGatewayAddress,
      xrplGatewayAbi,
      config.signer || config.provider
    );
  }

  /**
   * Register XRPL account with gateway
   */
  async registerAccount(xrplAddress: string): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for registerAccount operation');
    }

    return this.xrplGateway.registerXRPLAccount(xrplAddress);
  }

  /**
   * Mint EVM tokens from XRPL proof
   */
  async mint(
    asset: string,
    amount: bigint,
    xrplTxHash: string,
    proof: string
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for mint operation');
    }

    return this.xrplGateway.mint(asset, amount, xrplTxHash, proof);
  }

  /**
   * Burn EVM tokens to send to XRPL
   */
  async burn(
    asset: string,
    amount: bigint,
    xrplDestination: string
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for burn operation');
    }

    return this.xrplGateway.burn(asset, amount, xrplDestination);
  }

  /**
   * Get account data for EVM address
   */
  async getAccountData(evmAddress: string): Promise<XRPLAccountData> {
    const data = await this.xrplGateway.getAccountData(evmAddress);
    return {
      xrplAddress: data[0],
      evmAddress: data[1],
      isRegistered: data[2],
      totalMinted: data[3],
      totalBurned: data[4],
      lastActivityTimestamp: data[5],
    };
  }

  /**
   * Get XRPL address for EVM address
   */
  async getXRPLAccount(evmAddress: string): Promise<string> {
    return this.xrplGateway.getXRPLAccount(evmAddress);
  }

  /**
   * Get EVM address for XRPL address
   */
  async getEVMAccount(xrplAddress: string): Promise<string> {
    return this.xrplGateway.getEVMAccount(xrplAddress);
  }

  /**
   * Get trustline balance for asset
   */
  async trustlineBalance(evmAddress: string, asset: string): Promise<bigint> {
    return this.xrplGateway.getTrustlineBalance(evmAddress, asset);
  }

  /**
   * Verify XRPL proof
   */
  async verifyProof(xrplTxHash: string, proof: string): Promise<boolean> {
    return this.xrplGateway.verifyProof(xrplTxHash, proof);
  }

  /**
   * Check if account is registered
   */
  async isRegistered(evmAddress: string): Promise<boolean> {
    return this.xrplGateway.isRegistered(evmAddress);
  }

  /**
   * Get mint history for address and asset
   */
  async getMintHistory(
    evmAddress: string,
    asset: string
  ): Promise<{ amounts: bigint[]; timestamps: bigint[] }> {
    const result = await this.xrplGateway.getMintHistory(evmAddress, asset);
    return {
      amounts: result[0],
      timestamps: result[1],
    };
  }

  /**
   * Get burn history for address and asset
   */
  async getBurnHistory(
    evmAddress: string,
    asset: string
  ): Promise<{ amounts: bigint[]; timestamps: bigint[] }> {
    const result = await this.xrplGateway.getBurnHistory(evmAddress, asset);
    return {
      amounts: result[0],
      timestamps: result[1],
    };
  }

  /**
   * Calculate net bridged amount (minted - burned)
   */
  async getNetBridgedAmount(evmAddress: string): Promise<bigint> {
    const accountData = await this.getAccountData(evmAddress);
    return accountData.totalMinted - accountData.totalBurned;
  }

  /**
   * Check if account has sufficient XRPL activity
   */
  async hasRecentActivity(evmAddress: string, maxAgeSeconds: number = 86400): Promise<boolean> {
    const accountData = await this.getAccountData(evmAddress);
    const currentTime = BigInt(Math.floor(Date.now() / 1000));
    const timeSinceLastActivity = currentTime - accountData.lastActivityTimestamp;
    return timeSinceLastActivity <= BigInt(maxAgeSeconds);
  }

  /**
   * Format XRPL address (add 'r' prefix if missing)
   */
  formatXRPLAddress(address: string): string {
    if (!address.startsWith('r')) {
      return 'r' + address;
    }
    return address;
  }

  /**
   * Validate XRPL address format
   */
  isValidXRPLAddress(address: string): boolean {
    // Basic validation: starts with 'r', 25-35 characters, alphanumeric
    const xrplRegex = /^r[1-9A-HJ-NP-Za-km-z]{24,34}$/;
    return xrplRegex.test(address);
  }

  /**
   * Estimate gas for mint operation
   */
  async estimateMintGas(
    asset: string,
    amount: bigint,
    xrplTxHash: string,
    proof: string
  ): Promise<bigint> {
    if (!this.config.signer) {
      throw new Error('Signer required for gas estimation');
    }

    return this.xrplGateway.mint.estimateGas(asset, amount, xrplTxHash, proof);
  }

  /**
   * Estimate gas for burn operation
   */
  async estimateBurnGas(
    asset: string,
    amount: bigint,
    xrplDestination: string
  ): Promise<bigint> {
    if (!this.config.signer) {
      throw new Error('Signer required for gas estimation');
    }

    return this.xrplGateway.burn.estimateGas(asset, amount, xrplDestination);
  }
}

export default XRPLIntegration;
