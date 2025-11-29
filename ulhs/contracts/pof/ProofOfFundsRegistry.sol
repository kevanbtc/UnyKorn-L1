// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";

/**
 * @title ProofOfFundsRegistry
 * @notice Registry for Proof-of-Funds (PoF) attestations and verifications
 * @dev Stores cryptographic proofs that assets are backed by real-world reserves
 * 
 * Architecture:
 * - PoF data can be IPFS hashes, Merkle roots, or attestation signatures
 * - Integrated with OracleManager for price feed correlation
 * - Supports periodic PoF updates (e.g., monthly audits)
 * - Used by Spokes to validate asset backing before allowing borrowing
 * 
 * Example Use Cases:
 * - Gold-backed tokens (PoF = physical gold audit report IPFS hash)
 * - Oil RWA tokens (PoF = storage facility inventory merkle root)
 * - Stablecoins (PoF = bank reserve attestation)
 */
contract ProofOfFundsRegistry is UUPSUpgradeable, AccessControlUpgradeable {
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    bytes32 public constant POF_PROVIDER_ROLE = keccak256("POF_PROVIDER_ROLE");

    /// @notice Proof-of-Funds record
    struct ProofOfFunds {
        bytes32 proofHash;              // IPFS hash, Merkle root, or attestation signature
        uint256 backedAmount;           // Amount of assets backed (in asset decimals)
        uint256 timestamp;              // Proof registration timestamp
        address provider;               // Address that submitted the proof
        string proofType;               // Proof type (e.g., "IPFS", "Merkle", "Signature")
        string metadata;                // Additional metadata (e.g., audit firm name)
        bool isActive;                  // Proof validity status
    }

    /// @dev Asset address => array of PoF records (historical)
    mapping(address => ProofOfFunds[]) public assetProofs;

    /// @dev Asset address => latest PoF index
    mapping(address => uint256) public latestProofIndex;

    /// @notice Emitted when new PoF is registered
    event ProofOfFundsRegistered(
        address indexed asset,
        bytes32 indexed proofHash,
        uint256 backedAmount,
        address indexed provider
    );

    /// @notice Emitted when PoF is invalidated
    event ProofOfFundsInvalidated(address indexed asset, uint256 indexed proofIndex);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initialize the ProofOfFundsRegistry contract
     * @param _admin Administrator address
     */
    function initialize(address _admin) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(OPERATOR_ROLE, _admin);
    }

    /**
     * @notice Register a new Proof-of-Funds
     * @param asset Asset address
     * @param proofHash IPFS hash, Merkle root, or attestation signature
     * @param backedAmount Amount of assets backed
     * @param proofType Proof type (e.g., "IPFS", "Merkle", "Signature")
     * @param metadata Additional metadata
     */
    function registerProofOfFunds(
        address asset,
        bytes32 proofHash,
        uint256 backedAmount,
        string memory proofType,
        string memory metadata
    ) external onlyRole(POF_PROVIDER_ROLE) {
        require(asset != address(0), "ProofOfFundsRegistry: zero address");
        require(proofHash != bytes32(0), "ProofOfFundsRegistry: zero hash");
        require(backedAmount > 0, "ProofOfFundsRegistry: zero amount");

        ProofOfFunds memory newProof = ProofOfFunds({
            proofHash: proofHash,
            backedAmount: backedAmount,
            timestamp: block.timestamp,
            provider: msg.sender,
            proofType: proofType,
            metadata: metadata,
            isActive: true
        });

        assetProofs[asset].push(newProof);
        latestProofIndex[asset] = assetProofs[asset].length - 1;

        emit ProofOfFundsRegistered(asset, proofHash, backedAmount, msg.sender);
    }

    /**
     * @notice Invalidate a PoF (e.g., after audit failure)
     * @param asset Asset address
     * @param proofIndex Index of proof to invalidate
     */
    function invalidateProof(
        address asset,
        uint256 proofIndex
    ) external onlyRole(OPERATOR_ROLE) {
        require(proofIndex < assetProofs[asset].length, "ProofOfFundsRegistry: invalid index");
        require(assetProofs[asset][proofIndex].isActive, "ProofOfFundsRegistry: already inactive");

        assetProofs[asset][proofIndex].isActive = false;

        emit ProofOfFundsInvalidated(asset, proofIndex);
    }

    /**
     * @notice Get latest PoF for an asset
     * @param asset Asset address
     * @return Latest ProofOfFunds record
     */
    function getLatestProof(address asset) external view returns (ProofOfFunds memory) {
        require(assetProofs[asset].length > 0, "ProofOfFundsRegistry: no proofs");
        return assetProofs[asset][latestProofIndex[asset]];
    }

    /**
     * @notice Get specific PoF by index
     * @param asset Asset address
     * @param proofIndex Proof index
     * @return ProofOfFunds record
     */
    function getProof(address asset, uint256 proofIndex) external view returns (ProofOfFunds memory) {
        require(proofIndex < assetProofs[asset].length, "ProofOfFundsRegistry: invalid index");
        return assetProofs[asset][proofIndex];
    }

    /**
     * @notice Get all PoF records for an asset
     * @param asset Asset address
     * @return Array of ProofOfFunds records
     */
    function getAllProofs(address asset) external view returns (ProofOfFunds[] memory) {
        return assetProofs[asset];
    }

    /**
     * @notice Get PoF count for an asset
     * @param asset Asset address
     * @return Number of PoF records
     */
    function getProofCount(address asset) external view returns (uint256) {
        return assetProofs[asset].length;
    }

    /**
     * @notice Verify if asset has active PoF
     * @param asset Asset address
     * @return True if active PoF exists
     */
    function hasActiveProof(address asset) external view returns (bool) {
        if (assetProofs[asset].length == 0) {
            return false;
        }
        return assetProofs[asset][latestProofIndex[asset]].isActive;
    }

    /**
     * @notice Add PoF provider
     * @param provider Address to grant POF_PROVIDER_ROLE
     */
    function addPofProvider(address provider) external onlyRole(OPERATOR_ROLE) {
        _grantRole(POF_PROVIDER_ROLE, provider);
    }

    /**
     * @notice Remove PoF provider
     * @param provider Address to revoke POF_PROVIDER_ROLE
     */
    function removePofProvider(address provider) external onlyRole(OPERATOR_ROLE) {
        _revokeRole(POF_PROVIDER_ROLE, provider);
    }

    /**
     * @dev UUPS upgrade authorization
     */
    function _authorizeUpgrade(address newImplementation)
        internal
        override
        onlyRole(DEFAULT_ADMIN_ROLE)
    {}
}
