// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/security/PausableUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title SpokeBase
 * @notice Client-specific borrowing engine for the Unykorn Liquidity Hub System
 * @dev Manages borrowing, repayment, and liquidation for a specific client/TLD
 * 
 * Architecture:
 * - Each Spoke represents an isolated lending domain (e.g., CelticSpoke, FTHSpoke, OilSpoke)
 * - Spokes borrow liquidity from one or more LiquidityHubs via credit lines
 * - Borrowers must provide collateral and maintain health factors
 * - Supports multi-asset collateral and cross-Hub borrowing
 * 
 * Example Deployments:
 * - CelticSpoke (Celtic Bank clients)
 * - FTHSpoke (FTH/FTHB clients)
 * - OilSpoke (Oil & Gas RWA clients)
 * - GoldSpoke (Gold-backed stablecoin clients)
 */
contract SpokeBase is 
    UUPSUpgradeable, 
    AccessControlUpgradeable, 
    ReentrancyGuardUpgradeable,
    PausableUpgradeable 
{
    using SafeERC20 for IERC20;

    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    bytes32 public constant LIQUIDATOR_ROLE = keccak256("LIQUIDATOR_ROLE");

    uint256 private constant PRECISION = 1e18;
    uint256 private constant HEALTH_FACTOR_LIQUIDATION_THRESHOLD = 1e18; // 1.0

    /// @notice Access modes for dual-mode architecture
    enum AccessMode {
        PERMISSIONLESS,  // Open DeFi - anyone can supply/borrow (Aave-style)
        PERMISSIONED     // Institutional - requires KYC/AML whitelist (FTH/Celtic-style)
    }

    /// @notice Current access mode for this Spoke
    AccessMode public accessMode;

    /// @notice Spoke configuration parameters
    struct SpokeConfig {
        string name;                    // Spoke display name (e.g., "Celtic Spoke")
        string clientTLD;               // Client top-level domain (e.g., "celtic.unykorn")
        address[] allowedAssets;        // Whitelisted assets for this Spoke
        AccessMode mode;                // PERMISSIONED or PERMISSIONLESS
        bool isActive;                  // Spoke operational status
    }

    /// @notice User position tracking
    struct UserPosition {
        mapping(address => uint256) collateral;     // Asset => collateral amount
        mapping(address => uint256) debt;           // Asset => debt amount
        uint256 healthFactor;                       // Position health (1e18 = 100%)
    }

    /// @notice Asset risk parameters
    struct AssetConfig {
        uint256 ltv;                    // Loan-to-value ratio (1e18 = 100%)
        uint256 liquidationThreshold;   // Liquidation trigger (1e18 = 100%)
        uint256 liquidationBonus;       // Liquidator reward (1e18 = 100%)
        uint256 supplyCap;              // Maximum supply cap
        uint256 borrowCap;              // Maximum borrow cap
        bool borrowingEnabled;          // Borrowing status for this asset
        bool isActive;                  // Asset active status
    }

    /// @notice Connected LiquidityHub reference
    struct HubConnection {
        address hubAddress;             // LiquidityHub contract address
        uint256 creditLimit;            // Credit line limit from this Hub
        uint256 creditUtilized;         // Currently utilized credit
        bool isActive;                  // Connection status
    }

    /// @dev Spoke configuration storage
    SpokeConfig public spokeConfig;

    /// @dev User address => UserPosition
    mapping(address => UserPosition) private userPositions;

    /// @dev Asset address => AssetConfig
    mapping(address => AssetConfig) public assetConfigs;

    /// @dev Hub address => HubConnection
    mapping(address => HubConnection) public hubConnections;

    /// @dev Array of connected Hub addresses
    address[] public connectedHubs;

    /// @dev Oracle manager contract address
    address public oracleManager;

    /// @dev Compliance registry contract address
    address public complianceRegistry;

    /// @notice Emitted when collateral is deposited
    event CollateralDeposited(address indexed user, address indexed asset, uint256 amount);

    /// @notice Emitted when collateral is withdrawn
    event CollateralWithdrawn(address indexed user, address indexed asset, uint256 amount);

    /// @notice Emitted when assets are borrowed
    event Borrowed(address indexed user, address indexed asset, uint256 amount);

    /// @notice Emitted when debt is repaid
    event Repaid(address indexed user, address indexed asset, uint256 amount);

    /// @notice Emitted when position is liquidated
    event Liquidated(
        address indexed borrower,
        address indexed liquidator,
        address indexed collateralAsset,
        address debtAsset,
        uint256 debtCovered,
        uint256 collateralSeized
    );

    /// @notice Emitted when Hub connection is created
    event HubConnected(address indexed hubAddress, uint256 creditLimit);

    /// @notice Emitted when asset configuration is updated
    event AssetConfigUpdated(address indexed asset, uint256 ltv, uint256 liquidationThreshold);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initialize the SpokeBase contract
     * @param _name Spoke display name
     * @param _clientTLD Client TLD
     * @param _admin Administrator address
     * @param _oracleManager Oracle manager contract address
     * @param _complianceRegistry Compliance registry contract address
     */
    function initialize(
        string memory _name,
        string memory _clientTLD,
        address _admin,
        address _oracleManager,
        address _complianceRegistry,
        AccessMode _accessMode
    ) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();
        __ReentrancyGuard_init();
        __Pausable_init();

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(OPERATOR_ROLE, _admin);

        spokeConfig = SpokeConfig({
            name: _name,
            clientTLD: _clientTLD,
            allowedAssets: new address[](0),
            mode: _accessMode,
            isActive: true
        });

        accessMode = _accessMode;
        oracleManager = _oracleManager;
        complianceRegistry = _complianceRegistry;
    }

    /**
     * @notice Deposit collateral
     * @param asset Collateral asset address
     * @param amount Amount to deposit
     */
    function depositCollateral(
        address asset,
        uint256 amount
    ) external nonReentrant whenNotPaused {
        require(amount > 0, "SpokeBase: zero amount");
        require(_isAssetAllowed(asset), "SpokeBase: asset not allowed");
        require(_canSupply(msg.sender), "SpokeBase: compliance check failed");

        AssetConfig memory config = assetConfigs[asset];
        require(config.isActive, "SpokeBase: asset inactive");

        IERC20(asset).safeTransferFrom(msg.sender, address(this), amount);
        userPositions[msg.sender].collateral[asset] += amount;

        _updateHealthFactor(msg.sender);

        emit CollateralDeposited(msg.sender, asset, amount);
    }

    /**
     * @notice Withdraw collateral
     * @param asset Collateral asset address
     * @param amount Amount to withdraw
     */
    function withdrawCollateral(
        address asset,
        uint256 amount
    ) external nonReentrant {
        require(amount > 0, "SpokeBase: zero amount");
        require(
            userPositions[msg.sender].collateral[asset] >= amount,
            "SpokeBase: insufficient collateral"
        );

        userPositions[msg.sender].collateral[asset] -= amount;
        _updateHealthFactor(msg.sender);

        require(
            userPositions[msg.sender].healthFactor >= HEALTH_FACTOR_LIQUIDATION_THRESHOLD,
            "SpokeBase: would become undercollateralized"
        );

        IERC20(asset).safeTransfer(msg.sender, amount);

        emit CollateralWithdrawn(msg.sender, asset, amount);
    }

    /**
     * @notice Borrow assets from connected Hub
     * @param asset Asset to borrow
     * @param amount Amount to borrow
     * @param hubAddress Hub to borrow from
     */
    function borrow(
        address asset,
        uint256 amount,
        address hubAddress
    ) external nonReentrant whenNotPaused {
        require(amount > 0, "SpokeBase: zero amount");
        require(_isAssetAllowed(asset), "SpokeBase: asset not allowed");
        require(_canBorrow(msg.sender), "SpokeBase: compliance check failed");

        AssetConfig memory config = assetConfigs[asset];
        require(config.isActive && config.borrowingEnabled, "SpokeBase: borrowing disabled");

        HubConnection storage hub = hubConnections[hubAddress];
        require(hub.isActive, "SpokeBase: hub not connected");
        require(
            hub.creditUtilized + amount <= hub.creditLimit,
            "SpokeBase: credit limit exceeded"
        );

        userPositions[msg.sender].debt[asset] += amount;
        _updateHealthFactor(msg.sender);

        require(
            userPositions[msg.sender].healthFactor >= HEALTH_FACTOR_LIQUIDATION_THRESHOLD,
            "SpokeBase: insufficient collateral"
        );

        // Request credit from Hub
        ILiquidityHub(hubAddress).allocateCreditToSpoke(asset, amount);
        hub.creditUtilized += amount;

        IERC20(asset).safeTransfer(msg.sender, amount);

        emit Borrowed(msg.sender, asset, amount);
    }

    /**
     * @notice Repay borrowed assets
     * @param asset Asset to repay
     * @param amount Amount to repay
     * @param hubAddress Hub to repay to
     */
    function repay(
        address asset,
        uint256 amount,
        address hubAddress
    ) external nonReentrant {
        require(amount > 0, "SpokeBase: zero amount");
        require(
            userPositions[msg.sender].debt[asset] >= amount,
            "SpokeBase: repay exceeds debt"
        );

        IERC20(asset).safeTransferFrom(msg.sender, address(this), amount);

        userPositions[msg.sender].debt[asset] -= amount;
        _updateHealthFactor(msg.sender);

        // Return credit to Hub
        IERC20(asset).approve(hubAddress, amount);
        ILiquidityHub(hubAddress).returnCreditFromSpoke(asset, amount);
        hubConnections[hubAddress].creditUtilized -= amount;

        emit Repaid(msg.sender, asset, amount);
    }

    /**
     * @notice Liquidate undercollateralized position
     * @param borrower Borrower to liquidate
     * @param collateralAsset Collateral to seize
     * @param debtAsset Debt to repay
     * @param debtToCover Amount of debt to cover
     * @param hubAddress Hub where debt originated
     */
    function liquidate(
        address borrower,
        address collateralAsset,
        address debtAsset,
        uint256 debtToCover,
        address hubAddress
    ) external nonReentrant onlyRole(LIQUIDATOR_ROLE) {
        require(
            userPositions[borrower].healthFactor < HEALTH_FACTOR_LIQUIDATION_THRESHOLD,
            "SpokeBase: position healthy"
        );

        require(
            userPositions[borrower].debt[debtAsset] >= debtToCover,
            "SpokeBase: invalid debt amount"
        );

        // Calculate collateral to seize
        AssetConfig memory collateralConfig = assetConfigs[collateralAsset];
        uint256 debtValueUSD = _getAssetValueUSD(debtAsset, debtToCover);
        uint256 collateralToSeize = (debtValueUSD * PRECISION) / _getAssetPriceUSD(collateralAsset);
        uint256 liquidationBonus = (collateralToSeize * collateralConfig.liquidationBonus) / PRECISION;
        uint256 totalCollateralSeized = collateralToSeize + liquidationBonus;

        require(
            userPositions[borrower].collateral[collateralAsset] >= totalCollateralSeized,
            "SpokeBase: insufficient collateral"
        );

        // Transfer debt payment from liquidator
        IERC20(debtAsset).safeTransferFrom(msg.sender, address(this), debtToCover);

        // Update borrower position
        userPositions[borrower].debt[debtAsset] -= debtToCover;
        userPositions[borrower].collateral[collateralAsset] -= totalCollateralSeized;
        _updateHealthFactor(borrower);

        // Return debt payment to Hub
        IERC20(debtAsset).approve(hubAddress, debtToCover);
        ILiquidityHub(hubAddress).returnCreditFromSpoke(debtAsset, debtToCover);
        hubConnections[hubAddress].creditUtilized -= debtToCover;

        // Transfer collateral to liquidator
        IERC20(collateralAsset).safeTransfer(msg.sender, totalCollateralSeized);

        emit Liquidated(
            borrower,
            msg.sender,
            collateralAsset,
            debtAsset,
            debtToCover,
            totalCollateralSeized
        );
    }

    /**
     * @notice Connect to a LiquidityHub
     * @param hubAddress Hub contract address
     * @param creditLimit Credit line limit
     */
    function connectToHub(
        address hubAddress,
        uint256 creditLimit
    ) external onlyRole(OPERATOR_ROLE) {
        require(hubAddress != address(0), "SpokeBase: zero address");
        require(hubConnections[hubAddress].hubAddress == address(0), "SpokeBase: hub already connected");

        hubConnections[hubAddress] = HubConnection({
            hubAddress: hubAddress,
            creditLimit: creditLimit,
            creditUtilized: 0,
            isActive: true
        });

        connectedHubs.push(hubAddress);

        emit HubConnected(hubAddress, creditLimit);
    }

    /**
     * @notice Configure asset risk parameters
     * @param asset Asset address
     * @param ltv Loan-to-value ratio
     * @param liquidationThreshold Liquidation trigger
     * @param liquidationBonus Liquidator reward
     * @param supplyCap Maximum supply cap
     * @param borrowCap Maximum borrow cap
     * @param borrowingEnabled Borrowing status
     */
    function configureAsset(
        address asset,
        uint256 ltv,
        uint256 liquidationThreshold,
        uint256 liquidationBonus,
        uint256 supplyCap,
        uint256 borrowCap,
        bool borrowingEnabled
    ) external onlyRole(OPERATOR_ROLE) {
        require(asset != address(0), "SpokeBase: zero address");
        require(ltv <= PRECISION, "SpokeBase: invalid ltv");
        require(liquidationThreshold <= PRECISION, "SpokeBase: invalid threshold");

        assetConfigs[asset] = AssetConfig({
            ltv: ltv,
            liquidationThreshold: liquidationThreshold,
            liquidationBonus: liquidationBonus,
            supplyCap: supplyCap,
            borrowCap: borrowCap,
            borrowingEnabled: borrowingEnabled,
            isActive: true
        });

        if (!_isAssetAllowed(asset)) {
            spokeConfig.allowedAssets.push(asset);
        }

        emit AssetConfigUpdated(asset, ltv, liquidationThreshold);
    }

    /**
     * @notice Get user account data
     * @param user User address
     * @return totalCollateralUSD Total collateral value in USD
     * @return totalDebtUSD Total debt value in USD
     * @return healthFactor Position health factor
     */
    function getUserAccountData(address user)
        external
        view
        returns (
            uint256 totalCollateralUSD,
            uint256 totalDebtUSD,
            uint256 healthFactor
        )
    {
        (totalCollateralUSD, totalDebtUSD) = _calculateAccountValues(user);
        healthFactor = userPositions[user].healthFactor;
    }

    /**
     * @notice Get user collateral for specific asset
     * @param user User address
     * @param asset Asset address
     * @return Collateral amount
     */
    function getUserCollateral(address user, address asset) external view returns (uint256) {
        return userPositions[user].collateral[asset];
    }

    /**
     * @notice Get user debt for specific asset
     * @param user User address
     * @param asset Asset address
     * @return Debt amount
     */
    function getUserDebt(address user, address asset) external view returns (uint256) {
        return userPositions[user].debt[asset];
    }

    /**
     * @dev Update user health factor
     */
    function _updateHealthFactor(address user) internal {
        (uint256 totalCollateralUSD, uint256 totalDebtUSD) = _calculateAccountValues(user);

        if (totalDebtUSD == 0) {
            userPositions[user].healthFactor = type(uint256).max;
        } else {
            userPositions[user].healthFactor = (totalCollateralUSD * PRECISION) / totalDebtUSD;
        }
    }

    /**
     * @dev Calculate total collateral and debt values in USD
     */
    function _calculateAccountValues(address user)
        internal
        view
        returns (uint256 totalCollateralUSD, uint256 totalDebtUSD)
    {
        for (uint256 i = 0; i < spokeConfig.allowedAssets.length; i++) {
            address asset = spokeConfig.allowedAssets[i];
            uint256 collateral = userPositions[user].collateral[asset];
            uint256 debt = userPositions[user].debt[asset];

            if (collateral > 0) {
                totalCollateralUSD += _getAssetValueUSD(asset, collateral);
            }
            if (debt > 0) {
                totalDebtUSD += _getAssetValueUSD(asset, debt);
            }
        }
    }

    /**
     * @dev Get asset value in USD
     */
    function _getAssetValueUSD(address asset, uint256 amount) internal view returns (uint256) {
        uint256 priceUSD = _getAssetPriceUSD(asset);
        return (amount * priceUSD) / PRECISION;
    }

    /**
     * @dev Get asset price from oracle (placeholder)
     */
    function _getAssetPriceUSD(address asset) internal view returns (uint256) {
        // TODO: Integrate with OracleManager
        return IOracleManager(oracleManager).getAssetPrice(asset);
    }

    /**
     * @dev Check if asset is allowed
     */
    function _isAssetAllowed(address asset) internal view returns (bool) {
        for (uint256 i = 0; i < spokeConfig.allowedAssets.length; i++) {
            if (spokeConfig.allowedAssets[i] == asset) {
                return true;
            }
        }
        return false;
    }

    /**
     * @dev Check if user can supply (dual-mode compliance check)
     * 
     * PERMISSIONLESS mode: Always returns true (open DeFi)
     * PERMISSIONED mode: Checks ComplianceRegistry for KYC/AML approval
     */
    function _canSupply(address user) internal view returns (bool) {
        if (accessMode == AccessMode.PERMISSIONLESS) {
            return true; // Open access
        }
        return IComplianceRegistry(complianceRegistry).canSupply(user);
    }

    /**
     * @dev Check if user can borrow (dual-mode compliance check)
     * 
     * PERMISSIONLESS mode: Always returns true (open DeFi)
     * PERMISSIONED mode: Checks ComplianceRegistry for KYC/AML approval
     */
    function _canBorrow(address user) internal view returns (bool) {
        if (accessMode == AccessMode.PERMISSIONLESS) {
            return true; // Open access
        }
        return IComplianceRegistry(complianceRegistry).canBorrow(user);
    }

    /**
     * @notice Set access mode for this Spoke (governance only)
     * @param _newMode New access mode (PERMISSIONED or PERMISSIONLESS)
     * 
     * Use cases:
     * - Convert public DeFi Spoke to institutional (add KYC requirement)
     * - Open up institutional Spoke for permissionless pilot
     */
    function setAccessMode(AccessMode _newMode) external onlyRole(DEFAULT_ADMIN_ROLE) {
        accessMode = _newMode;
        spokeConfig.mode = _newMode;
    }

    /**
     * @notice Pause Spoke operations
     */
    function pause() external onlyRole(OPERATOR_ROLE) {
        _pause();
    }

    /**
     * @notice Unpause Spoke operations
     */
    function unpause() external onlyRole(OPERATOR_ROLE) {
        _unpause();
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

/**
 * @title ILiquidityHub
 * @notice Interface for LiquidityHub contract
 */
interface ILiquidityHub {
    function allocateCreditToSpoke(address asset, uint256 amount) external;
    function returnCreditFromSpoke(address asset, uint256 amount) external;
}

/**
 * @title IOracleManager
 * @notice Interface for OracleManager contract
 */
interface IOracleManager {
    function getAssetPrice(address asset) external view returns (uint256);
}

/**
 * @title IComplianceRegistry
 * @notice Interface for ComplianceRegistry contract
 */
interface IComplianceRegistry {
    function canSupply(address user) external view returns (bool);
    function canBorrow(address user) external view returns (bool);
}
