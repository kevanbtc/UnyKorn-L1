/**
 * @file pof-integration.ts
 * @description Proof-of-Funds integration SDK for ULHS protocol
 * @version 1.0.0
 */

import { ethers } from 'ethers';

export interface PoFIntegrationConfig {
  pofRegistryAddress: string;
  provider: ethers.Provider;
  signer?: ethers.Signer;
}

export interface ProofOfFunds {
  attestationId: string;
  attester: string;
  subject: string;
  asset: string;
  amount: bigint;
  timestamp: bigint;
  expiresAt: bigint;
  isValid: boolean;
  attestationType: number; // 0=Bank, 1=Custodian, 2=Oracle, 3=Auditor
}

export interface AttesterProfile {
  attester: string;
  name: string;
  isApproved: boolean;
  totalAttestations: bigint;
  validAttestations: bigint;
  revokedAttestations: bigint;
  reputation: number; // Basis points
}

export interface BackingRatio {
  asset: string;
  totalClaims: bigint;
  totalProofs: bigint;
  ratio: number; // Percentage (100 = 100%)
  isFullyBacked: boolean;
}

export class PoFIntegration {
  private pofRegistry: ethers.Contract;
  private config: PoFIntegrationConfig;

  constructor(config: PoFIntegrationConfig) {
    this.config = config;

    // ProofOfFundsRegistry ABI
    const pofRegistryAbi = [
      'function submitAttestation(string attestationId, address subject, address asset, uint256 amount, uint256 expiresAt, uint8 attestationType, bytes signature)',
      'function revokeAttestation(string attestationId)',
      'function verifyAttestation(string attestationId) view returns (bool)',
      'function getAttestation(string attestationId) view returns (tuple(string attestationId, address attester, address subject, address asset, uint256 amount, uint256 timestamp, uint256 expiresAt, bool isValid, uint8 attestationType))',
      'function getAttestationsBySubject(address subject) view returns (string[] attestationIds)',
      'function getAttestationsByAsset(address asset) view returns (string[] attestationIds)',
      'function getAttesterProfile(address attester) view returns (tuple(address attester, string name, bool isApproved, uint256 totalAttestations, uint256 validAttestations, uint256 revokedAttestations, uint256 reputation))',
      'function registerAttester(address attester, string name)',
      'function approveAttester(address attester)',
      'function revokeAttester(address attester)',
      'function getBackingRatio(address asset) view returns (uint256 totalClaims, uint256 totalProofs, uint256 ratio, bool isFullyBacked)',
      'function getTotalBacking() view returns (uint256)',
      'function isAttesterApproved(address attester) view returns (bool)',
    ];

    this.pofRegistry = new ethers.Contract(
      config.pofRegistryAddress,
      pofRegistryAbi,
      config.signer || config.provider
    );
  }

  /**
   * Submit Proof-of-Funds attestation
   */
  async submit(
    attestationId: string,
    subject: string,
    asset: string,
    amount: bigint,
    expiresAt: bigint,
    attestationType: number,
    signature: string
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for submit operation');
    }

    return this.pofRegistry.submitAttestation(
      attestationId,
      subject,
      asset,
      amount,
      expiresAt,
      attestationType,
      signature
    );
  }

  /**
   * Revoke attestation
   */
  async revoke(attestationId: string): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for revoke operation');
    }

    return this.pofRegistry.revokeAttestation(attestationId);
  }

  /**
   * Verify attestation validity
   */
  async verify(attestationId: string): Promise<boolean> {
    return this.pofRegistry.verifyAttestation(attestationId);
  }

  /**
   * Get attestation details
   */
  async getAttestation(attestationId: string): Promise<ProofOfFunds> {
    const data = await this.pofRegistry.getAttestation(attestationId);
    return {
      attestationId: data[0],
      attester: data[1],
      subject: data[2],
      asset: data[3],
      amount: data[4],
      timestamp: data[5],
      expiresAt: data[6],
      isValid: data[7],
      attestationType: data[8],
    };
  }

  /**
   * Get all attestations for subject
   */
  async getAttestationsBySubject(subject: string): Promise<string[]> {
    return this.pofRegistry.getAttestationsBySubject(subject);
  }

  /**
   * Get all attestations for asset
   */
  async getAttestationsByAsset(asset: string): Promise<string[]> {
    return this.pofRegistry.getAttestationsByAsset(asset);
  }

  /**
   * Get attestation history for subject
   */
  async history(subject: string): Promise<ProofOfFunds[]> {
    const attestationIds = await this.getAttestationsBySubject(subject);
    const attestations: ProofOfFunds[] = [];

    for (const id of attestationIds) {
      const attestation = await this.getAttestation(id);
      attestations.push(attestation);
    }

    return attestations;
  }

  /**
   * Get attester profile
   */
  async getAttesterProfile(attester: string): Promise<AttesterProfile> {
    const data = await this.pofRegistry.getAttesterProfile(attester);
    return {
      attester: data[0],
      name: data[1],
      isApproved: data[2],
      totalAttestations: data[3],
      validAttestations: data[4],
      revokedAttestations: data[5],
      reputation: Number(data[6]),
    };
  }

  /**
   * Register new attester
   */
  async registerAttester(
    attester: string,
    name: string
  ): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for registerAttester operation');
    }

    return this.pofRegistry.registerAttester(attester, name);
  }

  /**
   * Approve attester
   */
  async approveAttester(attester: string): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for approveAttester operation');
    }

    return this.pofRegistry.approveAttester(attester);
  }

  /**
   * Revoke attester approval
   */
  async revokeAttester(attester: string): Promise<ethers.ContractTransactionResponse> {
    if (!this.config.signer) {
      throw new Error('Signer required for revokeAttester operation');
    }

    return this.pofRegistry.revokeAttester(attester);
  }

  /**
   * Get backing ratio for asset
   */
  async backingRatio(asset: string): Promise<BackingRatio> {
    const data = await this.pofRegistry.getBackingRatio(asset);
    return {
      asset,
      totalClaims: data[0],
      totalProofs: data[1],
      ratio: Number(data[2]),
      isFullyBacked: data[3],
    };
  }

  /**
   * Get total backing across all assets
   */
  async getTotalBacking(): Promise<bigint> {
    return this.pofRegistry.getTotalBacking();
  }

  /**
   * Check if attester is approved
   */
  async isAttesterApproved(attester: string): Promise<boolean> {
    return this.pofRegistry.isAttesterApproved(attester);
  }

  /**
   * Get valid (non-expired, non-revoked) attestations for subject
   */
  async getValidAttestations(subject: string): Promise<ProofOfFunds[]> {
    const allAttestations = await this.history(subject);
    const currentTime = BigInt(Math.floor(Date.now() / 1000));

    return allAttestations.filter(
      (attestation) =>
        attestation.isValid &&
        attestation.expiresAt > currentTime
    );
  }

  /**
   * Calculate total attested funds for subject
   */
  async getTotalAttestedFunds(subject: string, asset?: string): Promise<bigint> {
    const validAttestations = await this.getValidAttestations(subject);
    
    let total = 0n;
    for (const attestation of validAttestations) {
      if (!asset || attestation.asset.toLowerCase() === asset.toLowerCase()) {
        total += attestation.amount;
      }
    }

    return total;
  }

  /**
   * Check if subject has sufficient backing
   */
  async hasSufficientBacking(
    subject: string,
    asset: string,
    requiredAmount: bigint
  ): Promise<boolean> {
    const totalBacking = await this.getTotalAttestedFunds(subject, asset);
    return totalBacking >= requiredAmount;
  }

  /**
   * Get attestation type name
   */
  getAttestationTypeName(type: number): string {
    const types = ['Bank', 'Custodian', 'Oracle', 'Auditor'];
    return types[type] || 'Unknown';
  }

  /**
   * Generate attestation ID
   */
  generateAttestationId(subject: string, asset: string, timestamp: number): string {
    const data = `${subject}-${asset}-${timestamp}`;
    return ethers.id(data).slice(0, 42); // Use first 20 bytes
  }

  /**
   * Calculate attester reliability score
   */
  calculateReliabilityScore(profile: AttesterProfile): number {
    if (profile.totalAttestations === 0n) return 0;
    
    const validRate = Number(profile.validAttestations) / Number(profile.totalAttestations);
    const reputationScore = profile.reputation / 10000; // Convert from basis points
    
    return (validRate * 0.7 + reputationScore * 0.3) * 100;
  }

  /**
   * Check if attestation is expired
   */
  isExpired(attestation: ProofOfFunds): boolean {
    const currentTime = BigInt(Math.floor(Date.now() / 1000));
    return attestation.expiresAt <= currentTime;
  }

  /**
   * Get time until attestation expires
   */
  getTimeUntilExpiry(attestation: ProofOfFunds): number {
    const currentTime = BigInt(Math.floor(Date.now() / 1000));
    if (attestation.expiresAt <= currentTime) return 0;
    return Number(attestation.expiresAt - currentTime);
  }
}

export default PoFIntegration;
