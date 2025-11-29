import { ethers, Contract, BigNumber, Signer } from 'ethers';

/**
 * Unykorn Liquidity Hub System SDK
 * 
 * Comprehensive TypeScript SDK for interacting with ULHS contracts
 * Supports Hubs, Spokes, Reserves, Assets, PoF, and Compliance
 */

export interface HubInfo {
  hubAddress: string;
  name: string;
  hubType: string;
  isActive: boolean;
  registeredAt: BigNumber;
}

export interface SpokeInfo {
  spokeAddress: string;
  name: string;
  clientTLD: string;
  isActive: boolean;
}

export interface AssetProfile {
  assetAddress: string;
  symbol: string;
  name: string;
  decimals: number;
  oracleAddress: string;
  volatilityIndex: BigNumber;
  allowedInHubs: boolean;
  allowedInSpokes: boolean;
  isActive: boolean;
}

export interface ProofOfFunds {
  proofHash: string;
  backedAmount: BigNumber;
  timestamp: BigNumber;
  provider: string;
  proofType: string;
  metadata: string;
  isActive: boolean;
}

export interface UserAccountData {
  totalCollateralUSD: BigNumber;
  totalDebtUSD: BigNumber;
  healthFactor: BigNumber;
}

export class UnykornLiquiditySDK {
  private provider: ethers.Provider;
  private signer?: Signer;
  private hubRegistryAddress: string;
  private assetRegistryAddress: string;
  private pofRegistryAddress: string;
  private complianceRegistryAddress: string;

  constructor(
    provider: ethers.Provider,
    hubRegistryAddress: string,
    assetRegistryAddress: string,
    pofRegistryAddress: string,
    complianceRegistryAddress: string,
    signer?: Signer
  ) {
    this.provider = provider;
    this.signer = signer;
    this.hubRegistryAddress = hubRegistryAddress;
    this.assetRegistryAddress = assetRegistryAddress;
    this.pofRegistryAddress = pofRegistryAddress;
    this.complianceRegistryAddress = complianceRegistryAddress;
  }

  /**
   * Connect signer for write operations
   */
  connect(signer: Signer): UnykornLiquiditySDK {
    this.signer = signer;
    return this;
  }

  /**
   * Get all registered LiquidityHubs
   */
  async getHubs(): Promise<HubInfo[]> {
    const hubRegistry = new Contract(
      this.hubRegistryAddress,
      ['function getAllHubs() view returns (address[])'],
      this.provider
    );
    const hubAddresses = await hubRegistry.getAllHubs();
    
    const hubs: HubInfo[] = [];
    for (const address of hubAddresses) {
      const hubContract = new Contract(
        address,
        ['function hubs(address) view returns (address, string, string, bool, uint256)'],
        this.provider
      );
      const hubData = await hubContract.hubs(address);
      hubs.push({
        hubAddress: address,
        name: hubData[1],
        hubType: hubData[2],
        isActive: hubData[3],
        registeredAt: hubData[4]
      });
    }
    return hubs;
  }

  /**
   * Get specific Hub by address
   */
  async getHub(hubAddress: string): Promise<HubInfo> {
    const hubRegistry = new Contract(
      this.hubRegistryAddress,
      ['function hubs(address) view returns (address, string, string, bool, uint256)'],
      this.provider
    );
    const hubData = await hubRegistry.hubs(hubAddress);
    return {
      hubAddress: hubData[0],
      name: hubData[1],
      hubType: hubData[2],
      isActive: hubData[3],
      registeredAt: hubData[4]
    };
  }

  /**
   * Get Hub available liquidity for asset
   */
  async getHubLiquidity(hubAddress: string, assetAddress: string): Promise<BigNumber> {
    const hub = new Contract(
      hubAddress,
      ['function getAvailableLiquidity(address) view returns (uint256)'],
      this.provider
    );
    return await hub.getAvailableLiquidity(assetAddress);
  }

  /**
   * Get all Spokes connected to a Hub
   */
  async getSpokes(hubAddress: string): Promise<string[]> {
    const hub = new Contract(
      hubAddress,
      ['function getAllSpokes() view returns (address[])'],
      this.provider
    );
    return await hub.getAllSpokes();
  }

  /**
   * Get all registered assets
   */
  async getAssets(): Promise<AssetProfile[]> {
    const assetRegistry = new Contract(
      this.assetRegistryAddress,
      ['function getAllAssets() view returns (address[])'],
      this.provider
    );
    const assetAddresses = await assetRegistry.getAllAssets();
    
    const assets: AssetProfile[] = [];
    for (const address of assetAddresses) {
      const assetContract = new Contract(
        this.assetRegistryAddress,
        ['function assetProfiles(address) view returns (address, string, string, uint8, address, uint256, bool, bool, bool, uint256)'],
        this.provider
      );
      const assetData = await assetContract.assetProfiles(address);
      assets.push({
        assetAddress: assetData[0],
        symbol: assetData[1],
        name: assetData[2],
        decimals: assetData[3],
        oracleAddress: assetData[4],
        volatilityIndex: assetData[5],
        allowedInHubs: assetData[6],
        allowedInSpokes: assetData[7],
        isActive: assetData[8]
      });
    }
    return assets;
  }

  /**
   * Supply collateral to Spoke
   */
  async supply(
    spokeAddress: string,
    assetAddress: string,
    amount: BigNumber
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.signer) throw new Error('Signer required for write operations');

    // Approve token transfer first
    const token = new Contract(
      assetAddress,
      ['function approve(address, uint256) returns (bool)'],
      this.signer
    );
    await token.approve(spokeAddress, amount);

    // Deposit collateral
    const spoke = new Contract(
      spokeAddress,
      ['function depositCollateral(address, uint256)'],
      this.signer
    );
    return await spoke.depositCollateral(assetAddress, amount);
  }

  /**
   * Borrow from Spoke
   */
  async borrow(
    spokeAddress: string,
    hubAddress: string,
    assetAddress: string,
    amount: BigNumber
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.signer) throw new Error('Signer required for write operations');

    const spoke = new Contract(
      spokeAddress,
      ['function borrow(address, uint256, address)'],
      this.signer
    );
    return await spoke.borrow(assetAddress, amount, hubAddress);
  }

  /**
   * Repay borrowed assets
   */
  async repay(
    spokeAddress: string,
    hubAddress: string,
    assetAddress: string,
    amount: BigNumber
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.signer) throw new Error('Signer required for write operations');

    // Approve token transfer first
    const token = new Contract(
      assetAddress,
      ['function approve(address, uint256) returns (bool)'],
      this.signer
    );
    await token.approve(spokeAddress, amount);

    // Repay debt
    const spoke = new Contract(
      spokeAddress,
      ['function repay(address, uint256, address)'],
      this.signer
    );
    return await spoke.repay(assetAddress, amount, hubAddress);
  }

  /**
   * Withdraw collateral from Spoke
   */
  async withdraw(
    spokeAddress: string,
    assetAddress: string,
    amount: BigNumber
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.signer) throw new Error('Signer required for write operations');

    const spoke = new Contract(
      spokeAddress,
      ['function withdrawCollateral(address, uint256)'],
      this.signer
    );
    return await spoke.withdrawCollateral(assetAddress, amount);
  }

  /**
   * Execute flash loan
   */
  async executeFlashLoan(
    hubAddress: string,
    receiverAddress: string,
    assetAddress: string,
    amount: BigNumber,
    params: string
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.signer) throw new Error('Signer required for write operations');

    const hub = new Contract(
      hubAddress,
      ['function executeFlashLoan(address, address, uint256, bytes)'],
      this.signer
    );
    return await hub.executeFlashLoan(receiverAddress, assetAddress, amount, params);
  }

  /**
   * Get user account data from Spoke
   */
  async getUserAccountData(spokeAddress: string, userAddress: string): Promise<UserAccountData> {
    const spoke = new Contract(
      spokeAddress,
      ['function getUserAccountData(address) view returns (uint256, uint256, uint256)'],
      this.provider
    );
    const data = await spoke.getUserAccountData(userAddress);
    return {
      totalCollateralUSD: data[0],
      totalDebtUSD: data[1],
      healthFactor: data[2]
    };
  }

  /**
   * Get Proof-of-Funds for asset
   */
  async getProofOfFunds(assetAddress: string): Promise<ProofOfFunds> {
    const pofRegistry = new Contract(
      this.pofRegistryAddress,
      ['function getLatestProof(address) view returns (bytes32, uint256, uint256, address, string, string, bool)'],
      this.provider
    );
    const pofData = await pofRegistry.getLatestProof(assetAddress);
    return {
      proofHash: pofData[0],
      backedAmount: pofData[1],
      timestamp: pofData[2],
      provider: pofData[3],
      proofType: pofData[4],
      metadata: pofData[5],
      isActive: pofData[6]
    };
  }

  /**
   * Check if user can supply
   */
  async canSupply(userAddress: string): Promise<boolean> {
    const compliance = new Contract(
      this.complianceRegistryAddress,
      ['function canSupply(address) view returns (bool)'],
      this.provider
    );
    return await compliance.canSupply(userAddress);
  }

  /**
   * Check if user can borrow
   */
  async canBorrow(userAddress: string): Promise<boolean> {
    const compliance = new Contract(
      this.complianceRegistryAddress,
      ['function canBorrow(address) view returns (bool)'],
      this.provider
    );
    return await compliance.canBorrow(userAddress);
  }
}

export default UnykornLiquiditySDK;
