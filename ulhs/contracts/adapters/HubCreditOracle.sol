// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";

/**
 * @title HubCreditOracle
 * @notice Tracks credit line utilization across all Hubs in real-time
 * @dev Provides liquidity availability queries for Spokes
 *      Integrates with Aave price oracles for cross-system pricing
 */
contract HubCreditOracle is UUPSUpgradeable, AccessControlUpgradeable {
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 public constant ORACLE_ROLE = keccak256("ORACLE_ROLE");

    /// @notice Hub Registry address
    address public hubRegistry;

    /// @notice Aave Price Oracle address (for USD conversion)
    address public aavePriceOracle;

    /// @notice Credit utilization data per Hub
    struct HubCreditData {
        uint256 totalCreditAllocated;  // Total credit lines allocated to Spokes
        uint256 totalCreditUtilized;   // Total credit currently used by Spokes
        uint256 totalLiquidityAvailable; // Total Hub liquidity
        uint256 lastUpdateTimestamp;
        bool isActive;
    }

    /// @notice Credit data per Spoke
    struct SpokeCreditData {
        uint256 creditLimit;          // Credit line allocated by Hub
        uint256 creditUsed;           // Credit currently utilized
        uint256 lastBorrowTimestamp;
        uint256 totalBorrowed;        // Lifetime borrowed amount
        uint256 totalRepaid;          // Lifetime repaid amount
    }

    /// @notice Hub credit data mapping
    mapping(address => HubCreditData) public hubCreditData;

    /// @notice Spoke credit data mapping (hub => spoke => data)
    mapping(address => mapping(address => SpokeCreditData)) public spokeCreditData;

    /// @notice Tracked Hubs
    address[] public trackedHubs;

    /// @notice Tracked Spokes per Hub
    mapping(address => address[]) public trackedSpokes;

    event HubCreditUpdated(
        address indexed hub,
        uint256 totalAllocated,
        uint256 totalUtilized,
        uint256 liquidityAvailable
    );

    event SpokeCreditUpdated(
        address indexed hub,
        address indexed spoke,
        uint256 creditLimit,
        uint256 creditUsed
    );

    event HubTracked(address indexed hub);
    event SpokeTracked(address indexed hub, address indexed spoke);
    event PriceOracleUpdated(address indexed oracle);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address _hubRegistry,
        address _aavePriceOracle,
        address _admin
    ) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();

        hubRegistry = _hubRegistry;
        aavePriceOracle = _aavePriceOracle;

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(UPGRADER_ROLE, _admin);
        _grantRole(ORACLE_ROLE, _admin);
    }

    /**
     * @notice Update Hub credit data
     * @dev Called by Hub after credit allocation/deallocation
     */
    function updateHubCredit(
        address hub,
        uint256 totalAllocated,
        uint256 totalUtilized,
        uint256 liquidityAvailable
    ) external onlyRole(ORACLE_ROLE) {
        HubCreditData storage data = hubCreditData[hub];
        
        // Track Hub if not already tracked
        if (!data.isActive) {
            trackedHubs.push(hub);
            data.isActive = true;
            emit HubTracked(hub);
        }

        data.totalCreditAllocated = totalAllocated;
        data.totalCreditUtilized = totalUtilized;
        data.totalLiquidityAvailable = liquidityAvailable;
        data.lastUpdateTimestamp = block.timestamp;

        emit HubCreditUpdated(hub, totalAllocated, totalUtilized, liquidityAvailable);
    }

    /**
     * @notice Update Spoke credit data
     * @dev Called by Spoke after borrow/repay
     */
    function updateSpokeCredit(
        address hub,
        address spoke,
        uint256 creditLimit,
        uint256 creditUsed,
        uint256 borrowed,
        uint256 repaid
    ) external onlyRole(ORACLE_ROLE) {
        SpokeCreditData storage data = spokeCreditData[hub][spoke];
        
        // Track Spoke if not already tracked
        if (data.creditLimit == 0 && creditLimit > 0) {
            trackedSpokes[hub].push(spoke);
            emit SpokeTracked(hub, spoke);
        }

        data.creditLimit = creditLimit;
        data.creditUsed = creditUsed;
        data.lastBorrowTimestamp = block.timestamp;
        data.totalBorrowed += borrowed;
        data.totalRepaid += repaid;

        emit SpokeCreditUpdated(hub, spoke, creditLimit, creditUsed);
    }

    /**
     * @notice Get available credit for Spoke
     * @return availableCredit Amount of credit available for borrowing
     */
    function getCreditAvailable(address hub, address spoke)
        external
        view
        returns (uint256 availableCredit)
    {
        SpokeCreditData memory spokeData = spokeCreditData[hub][spoke];
        
        if (spokeData.creditLimit > spokeData.creditUsed) {
            availableCredit = spokeData.creditLimit - spokeData.creditUsed;
        } else {
            availableCredit = 0;
        }
    }

    /**
     * @notice Get Hub utilization rate
     * @return utilizationRate Percentage in basis points (10000 = 100%)
     */
    function getHubUtilizationRate(address hub)
        external
        view
        returns (uint256 utilizationRate)
    {
        HubCreditData memory data = hubCreditData[hub];
        
        if (data.totalCreditAllocated == 0) {
            return 0;
        }

        utilizationRate = (data.totalCreditUtilized * 10000) / data.totalCreditAllocated;
    }

    /**
     * @notice Get Spoke utilization rate
     * @return utilizationRate Percentage in basis points (10000 = 100%)
     */
    function getSpokeUtilizationRate(address hub, address spoke)
        external
        view
        returns (uint256 utilizationRate)
    {
        SpokeCreditData memory data = spokeCreditData[hub][spoke];
        
        if (data.creditLimit == 0) {
            return 0;
        }

        utilizationRate = (data.creditUsed * 10000) / data.creditLimit;
    }

    /**
     * @notice Get total liquidity across all Hubs
     * @return totalLiquidity Sum of all Hub liquidity
     */
    function getTotalLiquidity() external view returns (uint256 totalLiquidity) {
        for (uint256 i = 0; i < trackedHubs.length; i++) {
            totalLiquidity += hubCreditData[trackedHubs[i]].totalLiquidityAvailable;
        }
    }

    /**
     * @notice Get total credit allocated across all Hubs
     * @return totalCredit Sum of all allocated credit lines
     */
    function getTotalCreditAllocated() external view returns (uint256 totalCredit) {
        for (uint256 i = 0; i < trackedHubs.length; i++) {
            totalCredit += hubCreditData[trackedHubs[i]].totalCreditAllocated;
        }
    }

    /**
     * @notice Get total credit utilized across all Hubs
     * @return totalUtilized Sum of all utilized credit
     */
    function getTotalCreditUtilized() external view returns (uint256 totalUtilized) {
        for (uint256 i = 0; i < trackedHubs.length; i++) {
            totalUtilized += hubCreditData[trackedHubs[i]].totalCreditUtilized;
        }
    }

    /**
     * @notice Get all tracked Hubs
     * @return hubs Array of Hub addresses
     */
    function getTrackedHubs() external view returns (address[] memory hubs) {
        hubs = trackedHubs;
    }

    /**
     * @notice Get all tracked Spokes for a Hub
     * @return spokes Array of Spoke addresses
     */
    function getTrackedSpokes(address hub) external view returns (address[] memory spokes) {
        spokes = trackedSpokes[hub];
    }

    /**
     * @notice Get asset price in USD
     * @dev Queries Aave Price Oracle
     * @return price Asset price with 8 decimals (e.g., $1.00 = 100000000)
     */
    function getAssetPrice(address asset) external view returns (uint256 price) {
        if (aavePriceOracle != address(0)) {
            price = IAavePriceOracle(aavePriceOracle).getAssetPrice(asset);
        } else {
            price = 1e8; // Fallback: $1.00
        }
    }

    /**
     * @notice Update Aave Price Oracle address
     */
    function setPriceOracle(address oracle) external onlyRole(DEFAULT_ADMIN_ROLE) {
        aavePriceOracle = oracle;
        emit PriceOracleUpdated(oracle);
    }

    /**
     * @notice Update Hub Registry address
     */
    function setHubRegistry(address registry) external onlyRole(DEFAULT_ADMIN_ROLE) {
        hubRegistry = registry;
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

interface IAavePriceOracle {
    function getAssetPrice(address asset) external view returns (uint256);
}
