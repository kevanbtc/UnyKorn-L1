// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";

/**
 * @title AaveAdapter
 * @notice Aave v3/v4 interface compatibility layer for ULHS
 * @dev Converts Aave-style function calls to ULHS internal operations
 *      Enables Aave frontends to interact with ULHS without modifications
 */
contract AaveAdapter is
    UUPSUpgradeable,
    AccessControlUpgradeable,
    ReentrancyGuardUpgradeable,
    PausableUpgradeable
{
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");

    /// @notice ULHS Hub address
    address public liquidityHub;

    /// @notice ULHS Spoke address (mapped per user or global)
    address public defaultSpoke;

    /// @notice Mapping of users to their preferred Spokes
    mapping(address => address) public userSpokes;

    /// @notice Aave-compatible reserve data structure
    struct ReserveData {
        uint256 liquidityIndex;
        uint256 variableBorrowIndex;
        uint256 currentLiquidityRate;
        uint256 currentVariableBorrowRate;
        uint256 currentStableBorrowRate;
        uint40 lastUpdateTimestamp;
        uint16 id;
        address aTokenAddress;
        address stableDebtTokenAddress;
        address variableDebtTokenAddress;
        address interestRateStrategyAddress;
        uint128 accruedToTreasury;
        uint128 unbacked;
        uint128 isolationModeTotalDebt;
    }

    /// @notice Aave-compatible user configuration data
    struct UserConfigurationMap {
        uint256 data;
    }

    event SpokeSet(address indexed user, address indexed spoke);
    event DefaultSpokeSet(address indexed spoke);
    event LiquidityHubSet(address indexed hub);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address _liquidityHub,
        address _defaultSpoke,
        address _admin
    ) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();
        __ReentrancyGuard_init();
        __Pausable_init();

        liquidityHub = _liquidityHub;
        defaultSpoke = _defaultSpoke;

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(UPGRADER_ROLE, _admin);
        _grantRole(OPERATOR_ROLE, _admin);
    }

    /**
     * @notice Supply assets (Aave IPool interface)
     * @dev Routes to ULHS spoke.supply()
     */
    function supply(
        address asset,
        uint256 amount,
        address onBehalfOf,
        uint16 /* referralCode */
    ) external nonReentrant whenNotPaused {
        address spoke = _getSpokeForUser(onBehalfOf);
        
        // Transfer tokens from msg.sender to this contract
        IERC20(asset).transferFrom(msg.sender, address(this), amount);
        
        // Approve spoke to spend tokens
        IERC20(asset).approve(spoke, amount);
        
        // Call spoke.supply()
        ISpoke(spoke).supply(asset, amount, onBehalfOf);
    }

    /**
     * @notice Withdraw assets (Aave IPool interface)
     * @dev Routes to ULHS spoke.withdraw()
     */
    function withdraw(
        address asset,
        uint256 amount,
        address to
    ) external nonReentrant whenNotPaused returns (uint256) {
        address spoke = _getSpokeForUser(msg.sender);
        
        // Call spoke.withdraw()
        uint256 withdrawn = ISpoke(spoke).withdraw(asset, amount, to);
        
        return withdrawn;
    }

    /**
     * @notice Borrow assets (Aave IPool interface)
     * @dev Routes to ULHS spoke.borrow()
     */
    function borrow(
        address asset,
        uint256 amount,
        uint256 interestRateMode, // 1 = stable, 2 = variable (ULHS uses variable)
        uint16 /* referralCode */,
        address onBehalfOf
    ) external nonReentrant whenNotPaused {
        require(interestRateMode == 2, "Only variable rate supported");
        
        address spoke = _getSpokeForUser(onBehalfOf);
        
        // Call spoke.borrow()
        ISpoke(spoke).borrow(asset, amount, onBehalfOf);
    }

    /**
     * @notice Repay borrowed assets (Aave IPool interface)
     * @dev Routes to ULHS spoke.repay()
     */
    function repay(
        address asset,
        uint256 amount,
        uint256 interestRateMode,
        address onBehalfOf
    ) external nonReentrant whenNotPaused returns (uint256) {
        require(interestRateMode == 2, "Only variable rate supported");
        
        address spoke = _getSpokeForUser(onBehalfOf);
        
        // Transfer tokens from msg.sender to this contract
        IERC20(asset).transferFrom(msg.sender, address(this), amount);
        
        // Approve spoke to spend tokens
        IERC20(asset).approve(spoke, amount);
        
        // Call spoke.repay()
        uint256 repaid = ISpoke(spoke).repay(asset, amount, onBehalfOf);
        
        return repaid;
    }

    /**
     * @notice Get reserve data (Aave IPool interface)
     * @dev Returns Aave-compatible reserve data structure
     */
    function getReserveData(address asset) external view returns (ReserveData memory) {
        address spoke = defaultSpoke;
        
        // Fetch ULHS reserve data and convert to Aave format
        ISpoke.ReserveInfo memory reserve = ISpoke(spoke).getReserveInfo(asset);
        
        ReserveData memory data;
        data.liquidityIndex = 1e27; // Simplified: 1:1 ratio
        data.variableBorrowIndex = 1e27;
        data.currentLiquidityRate = reserve.supplyAPY;
        data.currentVariableBorrowRate = reserve.borrowAPY;
        data.currentStableBorrowRate = 0; // Not supported
        data.lastUpdateTimestamp = uint40(block.timestamp);
        data.id = 0; // Simplified
        
        return data;
    }

    /**
     * @notice Get user account data (Aave IPool interface)
     * @dev Returns Aave-compatible account data
     */
    function getUserAccountData(address user)
        external
        view
        returns (
            uint256 totalCollateralBase,
            uint256 totalDebtBase,
            uint256 availableBorrowsBase,
            uint256 currentLiquidationThreshold,
            uint256 ltv,
            uint256 healthFactor
        )
    {
        address spoke = _getSpokeForUser(user);
        
        // Fetch ULHS account data
        ISpoke.AccountData memory account = ISpoke(spoke).getAccountData(user);
        
        totalCollateralBase = account.totalCollateral;
        totalDebtBase = account.totalDebt;
        availableBorrowsBase = account.borrowCapacity;
        currentLiquidationThreshold = account.liquidationThreshold;
        ltv = account.loanToValue;
        healthFactor = account.healthFactor;
    }

    /**
     * @notice Get user configuration (Aave IPool interface)
     * @dev Returns bitmap of user's active reserves
     */
    function getUserConfiguration(address user)
        external
        view
        returns (UserConfigurationMap memory)
    {
        // Simplified: return empty bitmap
        UserConfigurationMap memory config;
        config.data = 0;
        return config;
    }

    /**
     * @notice Set user's preferred Spoke
     * @dev Allows users to choose which Spoke to use (PERMISSIONED vs PERMISSIONLESS)
     */
    function setUserSpoke(address spoke) external {
        userSpokes[msg.sender] = spoke;
        emit SpokeSet(msg.sender, spoke);
    }

    /**
     * @notice Set default Spoke for new users
     * @dev Only callable by OPERATOR_ROLE
     */
    function setDefaultSpoke(address spoke) external onlyRole(OPERATOR_ROLE) {
        defaultSpoke = spoke;
        emit DefaultSpokeSet(spoke);
    }

    /**
     * @notice Set LiquidityHub address
     * @dev Only callable by OPERATOR_ROLE
     */
    function setLiquidityHub(address hub) external onlyRole(OPERATOR_ROLE) {
        liquidityHub = hub;
        emit LiquidityHubSet(hub);
    }

    /**
     * @notice Pause contract
     */
    function pause() external onlyRole(OPERATOR_ROLE) {
        _pause();
    }

    /**
     * @notice Unpause contract
     */
    function unpause() external onlyRole(OPERATOR_ROLE) {
        _unpause();
    }

    /**
     * @dev Get Spoke address for user (returns user's preferred or default)
     */
    function _getSpokeForUser(address user) internal view returns (address) {
        address spoke = userSpokes[user];
        return spoke != address(0) ? spoke : defaultSpoke;
    }

    /**
     * @dev Authorize upgrade (UUPS pattern)
     */
    function _authorizeUpgrade(address newImplementation)
        internal
        override
        onlyRole(UPGRADER_ROLE)
    {}
}

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function approve(address spender, uint256 amount) external returns (bool);
}

interface ISpoke {
    struct ReserveInfo {
        uint256 totalSupply;
        uint256 totalBorrowed;
        uint256 supplyAPY;
        uint256 borrowAPY;
        uint256 utilizationRate;
    }

    struct AccountData {
        uint256 totalCollateral;
        uint256 totalDebt;
        uint256 borrowCapacity;
        uint256 healthFactor;
        uint256 liquidationThreshold;
        uint256 loanToValue;
    }

    function supply(address asset, uint256 amount, address onBehalfOf) external;
    function withdraw(address asset, uint256 amount, address to) external returns (uint256);
    function borrow(address asset, uint256 amount, address onBehalfOf) external;
    function repay(address asset, uint256 amount, address onBehalfOf) external returns (uint256);
    function getReserveInfo(address asset) external view returns (ReserveInfo memory);
    function getAccountData(address user) external view returns (AccountData memory);
}
