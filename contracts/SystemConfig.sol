// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./lib/UnykornRWABase.sol";

/**
 * @title SystemConfig
 * @notice Central registry binding all RWA protocol modules together
 * @dev Implements service discovery, version management, and access control for the entire ecosystem
 * 
 * ARCHITECTURE:
 * - Single source of truth for all contract addresses
 * - Version tracking for upgrades and migrations
 * - Role-based access control delegation
 * - Emergency circuit breakers (protocol-wide pause)
 * - Fee configuration (protocol fees, treasury routing)
 * - Oracle registry (price feeds, proof validators)
 * 
 * CONTRACT REGISTRY:
 * - Core Modules:
 *   - VaultProofNFT: Asset identity layer
 *   - ComplianceRegistry: KYC/AML/sanctions enforcement
 *   - CollateralManager: Vault engine for lending
 *   - UnyUSDStablecoin: Overcollateralized stablecoin
 *   - FractionalRWA: Security tokens (ERC-1400)
 * - Support Services:
 *   - Oracle: Asset valuation feeds
 *   - Treasury: Protocol fee collection
 *   - Notary: Proof-of-Funds validation
 *   - Liquidator: Automated liquidation bot
 * 
 * LIFECYCLE MANAGEMENT:
 * - Deploy Phase: Set all contract addresses
 * - Integration Phase: Wire all cross-contract dependencies
 * - Activation Phase: Enable protocol operations
 * - Upgrade Phase: Version bump, migration support
 * 
 * USE CASES:
 * - Smart contract discovery (getContract("VaultProofNFT"))
 * - Version validation (require v1.2.0+)
 * - Emergency pause (circuit breaker)
 * - Fee updates (protocol treasury)
 * - Oracle management (add/remove price feeds)
 * 
 * @custom:security-contact security@unykorn.org
 * @custom:version 1.0.0
 * @custom:chain-id 1337
 * @custom:audit-status pending
 */
contract SystemConfig is UnykornAccessControl, UnykornPausable {
    // ============================================================================
    // STATE VARIABLES - CONTRACT REGISTRY
    // ============================================================================
    
    /// @notice VaultProofNFT (asset identity)
    address public vaultProofNFT;
    
    /// @notice ComplianceRegistry (KYC/AML)
    address public complianceRegistry;
    
    /// @notice CollateralManager (vault engine)
    address public collateralManager;
    
    /// @notice UnyUSDStablecoin (overcollateralized stablecoin)
    address public stablecoin;
    
    /// @notice FractionalRWA (security tokens)
    address public fractionalRWA;
    
    /// @notice Oracle (price feeds)
    address public oracle;
    
    /// @notice Treasury (fee collection)
    address public treasury;
    
    /// @notice Notary (proof validation)
    address public notary;
    
    /// @notice Liquidator (automated liquidations)
    address public liquidator;
    
    // ============================================================================
    // STATE VARIABLES - PROTOCOL CONFIGURATION
    // ============================================================================
    
    /// @notice Protocol version (semver: major.minor.patch)
    string public version;
    
    /// @notice Protocol deployment timestamp
    uint256 public immutable deployedAt;
    
    /// @notice Protocol activation status
    bool public isActive;
    
    /// @notice Emergency circuit breaker (all modules paused)
    bool public emergencyShutdown;
    
    /// @notice Protocol fee (basis points, e.g., 50 = 0.5%)
    uint256 public protocolFeeBPS;
    
    /// @notice Liquidation penalty (basis points, e.g., 1000 = 10%)
    uint256 public liquidationPenaltyBPS;
    
    /// @notice Minimum collateral ratio (basis points, e.g., 12000 = 120%)
    uint256 public minCollateralRatioBPS;
    
    /// @notice Maximum LTV (basis points, e.g., 8000 = 80%)
    uint256 public maxLTVBPS;
    
    /// @notice Grace period for liquidations (seconds)
    uint256 public liquidationGracePeriod;
    
    /// @notice Supported jurisdictions (ISO 3166-1 alpha-2)
    mapping(string => bool) private _supportedJurisdictions;
    
    /// @notice Supported asset types (IPFS CID → enabled)
    mapping(bytes32 => bool) private _supportedAssetTypes;
    
    /// @notice Contract name registry (name → address)
    mapping(string => address) private _contractRegistry;
    
    /// @notice Version history (version string → deployment timestamp)
    mapping(string => uint256) private _versionHistory;
    
    // ============================================================================
    // CONSTANTS
    // ============================================================================
    
    /// @notice Maximum protocol fee (5%)
    uint256 public constant MAX_PROTOCOL_FEE_BPS = 500;
    
    /// @notice Maximum liquidation penalty (25%)
    uint256 public constant MAX_LIQUIDATION_PENALTY_BPS = 2500;
    
    /// @notice Minimum collateral ratio floor (110%)
    uint256 public constant MIN_COLLATERAL_RATIO_FLOOR = 11000;
    
    /// @notice Maximum LTV ceiling (90%)
    uint256 public constant MAX_LTV_CEILING = 9000;
    
    /// @notice Basis points denominator
    uint256 public constant BASIS_POINTS = 10000;
    
    // ============================================================================
    // ERRORS
    // ============================================================================
    
    error InvalidParameters();
    error ContractNotRegistered(string name);
    error ProtocolAlreadyActive();
    error ProtocolNotActive();
    error CoreModuleNotRegistered(string name);
    error EmergencyShutdownActive();
    error NoEmergencyShutdown();
    error ParameterOutOfBounds();
    error InvalidJurisdiction();
    
    // ============================================================================
    // EVENTS
    // ============================================================================
    
    event ContractRegistered(string indexed name, address indexed contractAddress);
    event ContractUpdated(string indexed name, address indexed oldAddress, address indexed newAddress);
    event ProtocolActivated(uint256 timestamp);
    event ProtocolDeactivated(uint256 timestamp);
    event EmergencyShutdownTriggered(uint256 timestamp);
    event EmergencyShutdownLifted(uint256 timestamp);
    event VersionUpdated(string oldVersion, string newVersion);
    event ProtocolFeeUpdated(uint256 oldFeeBPS, uint256 newFeeBPS);
    event LiquidationPenaltyUpdated(uint256 oldPenalty, uint256 newPenalty);
    event CollateralRatioUpdated(uint256 oldRatio, uint256 newRatio);
    event MaxLTVUpdated(uint256 oldLTV, uint256 newLTV);
    event GracePeriodUpdated(uint256 oldPeriod, uint256 newPeriod);
    event JurisdictionAdded(string indexed jurisdiction);
    event JurisdictionRemoved(string indexed jurisdiction);
    event AssetTypeAdded(bytes32 indexed assetTypeCID);
    event AssetTypeRemoved(bytes32 indexed assetTypeCID);
    
    // ============================================================================
    // CONSTRUCTOR
    // ============================================================================
    
    /**
     * @notice Initialize SystemConfig
     * @param admin_ Address to receive ADMIN_ROLE
     * @param version_ Initial version string (e.g., "1.0.0")
     */
    constructor(address admin_, string memory version_) {
        UnykornValidation.requireNonZero(admin_);
        if (bytes(version_).length == 0) revert InvalidParameters();
        
        // Grant roles
        _initializeRole(UnykornRoles.ADMIN_ROLE, admin_);
        _initializeRole(UnykornRoles.PAUSER_ROLE, admin_);
        
        version = version_;
        deployedAt = block.timestamp;
        _versionHistory[version_] = block.timestamp;
        
        // Set default protocol parameters (MakerDAO-inspired)
        protocolFeeBPS = 50; // 0.5%
        liquidationPenaltyBPS = 1000; // 10%
        minCollateralRatioBPS = 12000; // 120%
        maxLTVBPS = 8000; // 80%
        liquidationGracePeriod = 24 hours;
        
        // Add default supported jurisdictions
        _supportedJurisdictions["US"] = true; // United States
        _supportedJurisdictions["GB"] = true; // United Kingdom
        _supportedJurisdictions["SG"] = true; // Singapore
        _supportedJurisdictions["CH"] = true; // Switzerland
        _supportedJurisdictions["AE"] = true; // UAE
    }
    
    // ============================================================================
    // CONTRACT REGISTRY FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Register core module addresses
     * @dev Should be called during initial deployment
     */
    function registerCoreModules(
        address vaultProofNFT_,
        address complianceRegistry_,
        address collateralManager_,
        address stablecoin_,
        address fractionalRWA_
    ) external onlyRole(UnykornRoles.ADMIN_ROLE) {
        UnykornValidation.requireNonZero(vaultProofNFT_);
        UnykornValidation.requireNonZero(complianceRegistry_);
        UnykornValidation.requireNonZero(collateralManager_);
        UnykornValidation.requireNonZero(stablecoin_);
        UnykornValidation.requireNonZero(fractionalRWA_);
        
        vaultProofNFT = vaultProofNFT_;
        complianceRegistry = complianceRegistry_;
        collateralManager = collateralManager_;
        stablecoin = stablecoin_;
        fractionalRWA = fractionalRWA_;
        
        _contractRegistry["VaultProofNFT"] = vaultProofNFT_;
        _contractRegistry["ComplianceRegistry"] = complianceRegistry_;
        _contractRegistry["CollateralManager"] = collateralManager_;
        _contractRegistry["UnyUSDStablecoin"] = stablecoin_;
        _contractRegistry["FractionalRWA"] = fractionalRWA_;
        
        emit ContractRegistered("VaultProofNFT", vaultProofNFT_);
        emit ContractRegistered("ComplianceRegistry", complianceRegistry_);
        emit ContractRegistered("CollateralManager", collateralManager_);
        emit ContractRegistered("UnyUSDStablecoin", stablecoin_);
        emit ContractRegistered("FractionalRWA", fractionalRWA_);
    }
    
    /**
     * @notice Register support service addresses
     */
    function registerSupportServices(
        address oracle_,
        address treasury_,
        address notary_,
        address liquidator_
    ) external onlyRole(UnykornRoles.ADMIN_ROLE) {
        UnykornValidation.requireNonZero(oracle_);
        UnykornValidation.requireNonZero(treasury_);
        UnykornValidation.requireNonZero(notary_);
        UnykornValidation.requireNonZero(liquidator_);
        
        oracle = oracle_;
        treasury = treasury_;
        notary = notary_;
        liquidator = liquidator_;
        
        _contractRegistry["Oracle"] = oracle_;
        _contractRegistry["Treasury"] = treasury_;
        _contractRegistry["Notary"] = notary_;
        _contractRegistry["Liquidator"] = liquidator_;
        
        emit ContractRegistered("Oracle", oracle_);
        emit ContractRegistered("Treasury", treasury_);
        emit ContractRegistered("Notary", notary_);
        emit ContractRegistered("Liquidator", liquidator_);
    }
    
    /**
     * @notice Update single contract address
     * @param name Contract name
     * @param newAddress New contract address
     */
    function updateContract(string memory name, address newAddress)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        UnykornValidation.requireNonZero(newAddress);
        
        address oldAddress = _contractRegistry[name];
        if (oldAddress == address(0)) revert ContractNotRegistered(name);
        
        _contractRegistry[name] = newAddress;
        
        // Update specific storage slots
        bytes32 nameHash = keccak256(bytes(name));
        if (nameHash == keccak256("VaultProofNFT")) vaultProofNFT = newAddress;
        else if (nameHash == keccak256("ComplianceRegistry")) complianceRegistry = newAddress;
        else if (nameHash == keccak256("CollateralManager")) collateralManager = newAddress;
        else if (nameHash == keccak256("UnyUSDStablecoin")) stablecoin = newAddress;
        else if (nameHash == keccak256("FractionalRWA")) fractionalRWA = newAddress;
        else if (nameHash == keccak256("Oracle")) oracle = newAddress;
        else if (nameHash == keccak256("Treasury")) treasury = newAddress;
        else if (nameHash == keccak256("Notary")) notary = newAddress;
        else if (nameHash == keccak256("Liquidator")) liquidator = newAddress;
        
        emit ContractUpdated(name, oldAddress, newAddress);
    }
    
    /**
     * @notice Get contract address by name
     * @param name Contract name
     * @return address Contract address
     */
    function getContract(string memory name) external view returns (address) {
        address contractAddress = _contractRegistry[name];
        if (contractAddress == address(0)) revert ContractNotRegistered(name);
        return contractAddress;
    }
    
    // ============================================================================
    // PROTOCOL LIFECYCLE FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Activate protocol (enable all operations)
     * @dev Checks that all core modules are registered
     */
    function activateProtocol() external onlyRole(UnykornRoles.ADMIN_ROLE) {
        if (isActive) revert ProtocolAlreadyActive();
        
        // Verify all core modules registered
        if (vaultProofNFT == address(0)) revert CoreModuleNotRegistered("VaultProofNFT");
        if (complianceRegistry == address(0)) revert CoreModuleNotRegistered("ComplianceRegistry");
        if (collateralManager == address(0)) revert CoreModuleNotRegistered("CollateralManager");
        if (stablecoin == address(0)) revert CoreModuleNotRegistered("UnyUSDStablecoin");
        if (treasury == address(0)) revert CoreModuleNotRegistered("Treasury");
        
        isActive = true;
        emit ProtocolActivated(block.timestamp);
    }
    
    /**
     * @notice Deactivate protocol (disable all operations)
     */
    function deactivateProtocol() external onlyRole(UnykornRoles.ADMIN_ROLE) {
        if (!isActive) revert ProtocolNotActive();
        
        isActive = false;
        emit ProtocolDeactivated(block.timestamp);
    }
    
    /**
     * @notice Trigger emergency shutdown (protocol-wide pause)
     * @dev Nuclear option - pauses all contracts
     */
    function triggerEmergencyShutdown() external onlyRole(UnykornRoles.ADMIN_ROLE) {
        if (emergencyShutdown) revert EmergencyShutdownActive();
        
        emergencyShutdown = true;
        isActive = false;
        
        emit EmergencyShutdownTriggered(block.timestamp);
    }
    
    /**
     * @notice Lift emergency shutdown
     */
    function liftEmergencyShutdown() external onlyRole(UnykornRoles.ADMIN_ROLE) {
        if (!emergencyShutdown) revert NoEmergencyShutdown();
        
        emergencyShutdown = false;
        
        emit EmergencyShutdownLifted(block.timestamp);
    }
    
    /**
     * @notice Update protocol version
     * @param newVersion New version string (e.g., "1.1.0")
     */
    function updateVersion(string memory newVersion)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (bytes(newVersion).length == 0) revert InvalidParameters();
        
        string memory oldVersion = version;
        version = newVersion;
        _versionHistory[newVersion] = block.timestamp;
        
        emit VersionUpdated(oldVersion, newVersion);
    }
    
    // ============================================================================
    // PROTOCOL PARAMETER FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Update protocol fee
     * @param feeBPS Fee in basis points (max 5%)
     */
    function setProtocolFee(uint256 feeBPS)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (feeBPS > MAX_PROTOCOL_FEE_BPS) revert ParameterOutOfBounds();
        
        uint256 oldFee = protocolFeeBPS;
        protocolFeeBPS = feeBPS;
        
        emit ProtocolFeeUpdated(oldFee, feeBPS);
    }
    
    /**
     * @notice Update liquidation penalty
     * @param penaltyBPS Penalty in basis points (max 25%)
     */
    function setLiquidationPenalty(uint256 penaltyBPS)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (penaltyBPS > MAX_LIQUIDATION_PENALTY_BPS) revert ParameterOutOfBounds();
        
        uint256 oldPenalty = liquidationPenaltyBPS;
        liquidationPenaltyBPS = penaltyBPS;
        
        emit LiquidationPenaltyUpdated(oldPenalty, penaltyBPS);
    }
    
    /**
     * @notice Update minimum collateral ratio
     * @param ratioBPS Ratio in basis points (min 110%)
     */
    function setMinCollateralRatio(uint256 ratioBPS)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (ratioBPS < MIN_COLLATERAL_RATIO_FLOOR) revert ParameterOutOfBounds();
        
        uint256 oldRatio = minCollateralRatioBPS;
        minCollateralRatioBPS = ratioBPS;
        
        emit CollateralRatioUpdated(oldRatio, ratioBPS);
    }
    
    /**
     * @notice Update maximum LTV
     * @param ltvBPS LTV in basis points (max 90%)
     */
    function setMaxLTV(uint256 ltvBPS)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (ltvBPS > MAX_LTV_CEILING) revert ParameterOutOfBounds();
        
        uint256 oldLTV = maxLTVBPS;
        maxLTVBPS = ltvBPS;
        
        emit MaxLTVUpdated(oldLTV, ltvBPS);
    }
    
    /**
     * @notice Update liquidation grace period
     * @param period Grace period in seconds
     */
    function setLiquidationGracePeriod(uint256 period)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        uint256 oldPeriod = liquidationGracePeriod;
        liquidationGracePeriod = period;
        
        emit GracePeriodUpdated(oldPeriod, period);
    }
    
    // ============================================================================
    // JURISDICTION & ASSET TYPE MANAGEMENT
    // ============================================================================
    
    /**
     * @notice Add supported jurisdiction
     * @param jurisdiction ISO 3166-1 alpha-2 code (e.g., "US")
     */
    function addJurisdiction(string memory jurisdiction)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (bytes(jurisdiction).length != 2) revert InvalidJurisdiction();
        
        _supportedJurisdictions[jurisdiction] = true;
        emit JurisdictionAdded(jurisdiction);
    }
    
    /**
     * @notice Remove supported jurisdiction
     * @param jurisdiction ISO 3166-1 alpha-2 code
     */
    function removeJurisdiction(string memory jurisdiction)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        _supportedJurisdictions[jurisdiction] = false;
        emit JurisdictionRemoved(jurisdiction);
    }
    
    /**
     * @notice Add supported asset type
     * @param assetTypeCID IPFS CID of asset type definition
     */
    function addAssetType(bytes32 assetTypeCID)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (assetTypeCID == bytes32(0)) revert ZeroAmount();
        
        _supportedAssetTypes[assetTypeCID] = true;
        emit AssetTypeAdded(assetTypeCID);
    }
    
    /**
     * @notice Remove supported asset type
     * @param assetTypeCID IPFS CID of asset type definition
     */
    function removeAssetType(bytes32 assetTypeCID)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        _supportedAssetTypes[assetTypeCID] = false;
        emit AssetTypeRemoved(assetTypeCID);
    }
    
    // ============================================================================
    // VIEW FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Check if protocol is operational
     * @return bool Operational status
     */
    function isOperational() external view returns (bool) {
        return isActive && !emergencyShutdown && !paused();
    }
    
    /**
     * @notice Check if jurisdiction is supported
     * @param jurisdiction ISO 3166-1 alpha-2 code
     * @return bool Supported status
     */
    function isJurisdictionSupported(string memory jurisdiction)
        external
        view
        returns (bool)
    {
        return _supportedJurisdictions[jurisdiction];
    }
    
    /**
     * @notice Check if asset type is supported
     * @param assetTypeCID IPFS CID of asset type
     * @return bool Supported status
     */
    function isAssetTypeSupported(bytes32 assetTypeCID)
        external
        view
        returns (bool)
    {
        return _supportedAssetTypes[assetTypeCID];
    }
    
    /**
     * @notice Get version deployment timestamp
     * @param versionString Version string
     * @return uint256 Deployment timestamp (0 = not deployed)
     */
    function getVersionTimestamp(string memory versionString)
        external
        view
        returns (uint256)
    {
        return _versionHistory[versionString];
    }
    
    /**
     * @notice Get all protocol parameters
     */
    function getProtocolParameters()
        external
        view
        returns (
            uint256 protocolFee,
            uint256 liquidationPenalty,
            uint256 minCollateralRatio,
            uint256 maxLTV,
            uint256 gracePeriod
        )
    {
        return (
            protocolFeeBPS,
            liquidationPenaltyBPS,
            minCollateralRatioBPS,
            maxLTVBPS,
            liquidationGracePeriod
        );
    }
    
    /**
     * @notice Check if all core modules are registered
     * @return bool Registration status
     */
    function areCoreModulesRegistered() external view returns (bool) {
        return vaultProofNFT != address(0)
            && complianceRegistry != address(0)
            && collateralManager != address(0)
            && stablecoin != address(0)
            && treasury != address(0);
    }
}
