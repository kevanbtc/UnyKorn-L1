// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title UnykornRWABase
 * @notice Foundation library for Unykorn L1 Real World Asset (RWA) infrastructure
 * @dev Production-grade base contracts, interfaces, errors, and events for the entire RWA ecosystem
 * @custom:security-contact security@unykorn.org
 * @custom:version 1.0.0
 * @custom:chain-id 1337
 */

// ============================================================================
// ERRORS - Explicit, gas-efficient error definitions
// ============================================================================

/// @notice Access control violations
error Unauthorized();
error InvalidRole(bytes32 role, address account);
error RoleAlreadyGranted(bytes32 role, address account);
error RoleNotGranted(bytes32 role, address account);
error CannotRenounceLastAdmin();

/// @notice Asset validation errors
error InvalidAssetId();
error AssetNotFound(uint256 assetId);
error AssetAlreadyExists(uint256 assetId);
error AssetIsLocked(uint256 assetId);
error AssetNotLocked(uint256 assetId);
error InvalidAssetState(uint256 assetId, uint8 currentState, uint8 requiredState);

/// @notice Proof-of-Funds validation errors
error InvalidProofDigest();
error ProofHasExpired(uint256 timestamp, uint256 expiry);
error ProofNotarizationMissing();
error ProofNotarizationInvalid();
error InsufficientCollateral(uint256 required, uint256 provided);

/// @notice Compliance violations
error ComplianceCheckFailed(address account);
error JurisdictionRestricted(address account, bytes2 jurisdiction);
error WalletIsFrozen(address account);
error TransferNotPermitted(address from, address to);
error KYCRequired(address account);

/// @notice Value and bounds errors
error ZeroAddress();
error ZeroAmount();
error InvalidAmount(uint256 amount);
error InsufficientBalance(uint256 available, uint256 required);
error ExceedsMaxSupply(uint256 requested, uint256 maxSupply);
error BelowMinimum(uint256 value, uint256 minimum);

/// @notice State management errors
error ContractIsPaused();
error ContractNotPaused();
error ReentrancyGuard();
error InvalidState(uint8 currentState, uint8 requiredState);

/// @notice Oracle and external data errors
error OracleStale();
error OracleNotSet();
error PriceFeedInvalid();

// ============================================================================
// ROLE DEFINITIONS - Unified access control roles across all contracts
// ============================================================================

library UnykornRoles {
    /// @notice Root administrator role (multi-sig recommended)
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    
    /// @notice Can mint new RWA tokens/NFTs
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    
    /// @notice Can burn RWA tokens/NFTs
    bytes32 public constant BURNER_ROLE = keccak256("BURNER_ROLE");
    
    /// @notice Can pause/unpause contracts
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    
    /// @notice Can validate and notarize proofs
    bytes32 public constant NOTARY_ROLE = keccak256("NOTARY_ROLE");
    
    /// @notice Can manage compliance rules and whitelists
    bytes32 public constant COMPLIANCE_ROLE = keccak256("COMPLIANCE_ROLE");
    
    /// @notice Can trigger liquidations
    bytes32 public constant LIQUIDATOR_ROLE = keccak256("LIQUIDATOR_ROLE");
    
    /// @notice Can update oracle feeds
    bytes32 public constant ORACLE_ROLE = keccak256("ORACLE_ROLE");
    
    /// @notice Can manage collateral operations
    bytes32 public constant COLLATERAL_MANAGER_ROLE = keccak256("COLLATERAL_MANAGER_ROLE");
}

// ============================================================================
// ENUMS - State machines and status flags
// ============================================================================

/// @notice RWA asset lifecycle states
enum AssetState {
    Pending,        // Initial state, awaiting validation
    Verified,       // Proof validated, asset exists
    Locked,         // Collateralized in vault
    Active,         // Actively generating value (e.g., stablecoin minted)
    Liquidating,    // Undercollateralized, liquidation in progress
    Redeemed,       // Asset returned to owner
    Burned          // Asset destroyed (NFT burned, token supply reduced)
}

/// @notice Compliance status for addresses
enum ComplianceStatus {
    Unknown,        // Not yet checked
    Pending,        // KYC submitted, awaiting approval
    Approved,       // Fully compliant
    Rejected,       // Failed compliance checks
    Frozen,         // Temporarily frozen by regulator/admin
    Sanctioned      // On sanctions list (OFAC, etc.)
}

/// @notice Proof-of-Funds validation levels
enum ProofLevel {
    None,           // No proof provided
    Basic,          // Simple attestation
    Notarized,      // Third-party notary verification
    Audited,        // Full audit trail
    Insured         // Insured by recognized entity
}

// ============================================================================
// STRUCTS - Core data structures
// ============================================================================

/**
 * @notice Comprehensive RWA asset metadata
 * @dev Immutable after verification to prevent storage corruption
 */
struct RWAAsset {
    uint256 id;                     // Unique asset identifier
    address owner;                  // Current legal owner
    AssetState state;               // Current lifecycle state
    ProofLevel proofLevel;          // Validation strength
    bytes32 proofDigest;            // IPFS CID or SHA-256 of proof documents
    bytes32 notarizationDigest;     // Notary signature digest
    uint256 valuationUSD;           // USD value (18 decimals)
    uint256 collateralRatio;        // Over-collateralization % (e.g., 12000 = 120%)
    uint256 lockedTimestamp;        // When asset was locked
    uint256 expiryTimestamp;        // Proof expiry (if applicable)
    bytes2 jurisdiction;            // ISO 3166-1 alpha-2 country code
    string assetType;               // e.g., "GOLD", "REAL_ESTATE", "INVOICE"
}

/**
 * @notice Compliance profile for an address
 */
struct ComplianceProfile {
    ComplianceStatus status;        // Current compliance state
    bytes2 jurisdiction;            // Registered jurisdiction
    uint256 kycTimestamp;           // When KYC was completed
    uint256 kycExpiry;              // KYC expiration (if applicable)
    bool accreditedInvestor;        // For securities compliance
    bytes32 kycDigest;              // Hash of KYC documents
}

/**
 * @notice Proof-of-Funds validation record
 */
struct ProofOfFunds {
    bytes32 digest;                 // IPFS CID or document hash
    bytes32 notarySignature;        // Notary's cryptographic signature
    address notary;                 // Notary's Unykorn address
    uint256 timestamp;              // Proof creation time
    uint256 expiry;                 // Proof expiration time
    ProofLevel level;               // Validation strength
    uint256 valuationUSD;           // Attested value (18 decimals)
    bool validated;                 // Whether proof passed all checks
}

// ============================================================================
// EVENTS - Audit trail for all critical operations
// ============================================================================
// Note: Events are declared in the abstract contracts and interfaces that use them

// ============================================================================
// INTERFACES - Standard interfaces for all RWA contracts
// ============================================================================

/**
 * @notice Core RWA asset management interface
 */
interface IUnykornRWAAsset {
    function createAsset(RWAAsset memory asset) external returns (uint256 assetId);
    function verifyAsset(uint256 assetId, ProofOfFunds memory proof) external;
    function lockAsset(uint256 assetId) external;
    function unlockAsset(uint256 assetId) external;
    function burnAsset(uint256 assetId) external;
    function getAsset(uint256 assetId) external view returns (RWAAsset memory);
    function getAssetState(uint256 assetId) external view returns (AssetState);
    function ownerOf(uint256 tokenId) external view returns (address);
    function isLocked(uint256 tokenId) external view returns (bool);
    function isProofExpired(uint256 tokenId) external view returns (bool);
}

/**
 * @notice Compliance registry interface
 */
interface IUnykornCompliance {
    function checkCompliance(address account) external view returns (bool);
    function freezeWallet(address account) external;
    function unfreezeWallet(address account) external;
    function canTransfer(address from, address to, uint256 amount) external view returns (bool);
    function isAccredited(address account) external view returns (bool);
}

/**
 * @notice Collateral manager interface
 */
interface IUnykornCollateral {
    function lockAndBorrow(uint256 nftId, uint256 borrowAmountUSD) external returns (uint256);
    function repayAndUnlock(uint256 nftId, uint256 repayAmountUSD) external;
    function getCollateralRatio(uint256 assetId) external view returns (uint256);
    function isUndercollateralized(uint256 nftId) external view returns (bool);
    function liquidate(uint256 assetId) external;
}

/**
 * @notice Proof validation interface
 */
interface IUnykornProofValidator {
    function validateProof(ProofOfFunds memory proof) external view returns (bool);
    function notarizeProof(uint256 assetId, bytes32 signature) external;
    function isProofExpired(uint256 assetId) external view returns (bool);
}

// ============================================================================
// ABSTRACT BASE CONTRACTS - Reusable security patterns
// ============================================================================

/**
 * @notice Role-based access control (production-grade)
 * @dev Gas-optimized, event-rich, multi-sig compatible
 */
abstract contract UnykornAccessControl {
    mapping(bytes32 => mapping(address => bool)) private _roles;
    mapping(bytes32 => uint256) private _roleCount;
    
    event RoleGranted(bytes32 indexed role, address indexed account, address indexed grantor);
    event RoleRevoked(bytes32 indexed role, address indexed account, address indexed revoker);
    
    modifier onlyRole(bytes32 role) {
        if (!hasRole(role, msg.sender)) revert InvalidRole(role, msg.sender);
        _;
    }
    
    function hasRole(bytes32 role, address account) public view returns (bool) {
        return _roles[role][account];
    }
    
    function grantRole(bytes32 role, address account) public virtual onlyRole(UnykornRoles.ADMIN_ROLE) {
        if (account == address(0)) revert ZeroAddress();
        if (_roles[role][account]) revert RoleAlreadyGranted(role, account);
        
        _roles[role][account] = true;
        _roleCount[role]++;
        
        emit RoleGranted(role, account, msg.sender);
    }
    
    function revokeRole(bytes32 role, address account) public virtual onlyRole(UnykornRoles.ADMIN_ROLE) {
        if (!_roles[role][account]) revert RoleNotGranted(role, account);
        
        // Prevent removing last admin
        if (role == UnykornRoles.ADMIN_ROLE && _roleCount[role] == 1) {
            revert CannotRenounceLastAdmin();
        }
        
        _roles[role][account] = false;
        _roleCount[role]--;
        
        emit RoleRevoked(role, account, msg.sender);
    }
    
    function _initializeRole(bytes32 role, address account) internal {
        _roles[role][account] = true;
        _roleCount[role]++;
    }
}

/**
 * @notice Pausable pattern for emergency stops
 */
abstract contract UnykornPausable is UnykornAccessControl {
    bool private _paused;
    
    event ContractPaused(address indexed pauser);
    event ContractUnpaused(address indexed unpauser);
    
    modifier whenNotPaused() {
        if (_paused) revert ContractIsPaused();
        _;
    }
    
    modifier whenPaused() {
        if (!_paused) revert ContractNotPaused();
        _;
    }
    
    function paused() public view returns (bool) {
        return _paused;
    }
    
    function pause() external onlyRole(UnykornRoles.PAUSER_ROLE) whenNotPaused {
        _pause();
    }
    
    function unpause() external onlyRole(UnykornRoles.PAUSER_ROLE) whenPaused {
        _unpause();
    }
    
    function _pause() internal {
        _paused = true;
        emit ContractPaused(msg.sender);
    }
    
    function _unpause() internal {
        _paused = false;
        emit ContractUnpaused(msg.sender);
    }
}

/**
 * @notice Reentrancy guard (gas-optimized)
 */
abstract contract UnykornReentrancyGuard {
    uint256 private constant _NOT_ENTERED = 1;
    uint256 private constant _ENTERED = 2;
    uint256 private _status;
    
    constructor() {
        _status = _NOT_ENTERED;
    }
    
    modifier nonReentrant() {
        if (_status == _ENTERED) revert ReentrancyGuard();
        _status = _ENTERED;
        _;
        _status = _NOT_ENTERED;
    }
}

// ============================================================================
// UTILITY FUNCTIONS - Reusable validation logic
// ============================================================================

library UnykornValidation {
    /**
     * @notice Validate address is not zero
     */
    function requireNonZero(address addr) internal pure {
        if (addr == address(0)) revert ZeroAddress();
    }
    
    /**
     * @notice Validate amount is not zero
     */
    function requireNonZero(uint256 amount) internal pure {
        if (amount == 0) revert ZeroAmount();
    }
    
    /**
     * @notice Validate collateral ratio meets minimum
     */
    function requireMinCollateral(uint256 ratio, uint256 minimum) internal pure {
        if (ratio < minimum) revert InsufficientCollateral(minimum, ratio);
    }
    
    /**
     * @notice Validate proof has not expired
     */
    function requireNotExpired(uint256 expiry) internal view {
        if (block.timestamp > expiry) revert ProofHasExpired(block.timestamp, expiry);
    }
}
