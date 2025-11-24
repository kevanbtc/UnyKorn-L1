// SPDX-License-Identifier: PROPRIETARY
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title LiquidityRouter
 * @notice Optimal path selection engine for multi-rail settlement
 * @dev Calculates best execution path across blockchain, SWIFT, Fedwire, and custodian rails
 * 
 * INSTITUTIONAL VOCABULARY:
 * - "Rail" = Settlement mechanism (blockchain/SWIFT/Fedwire/custodian)
 * - "Liquidity View" = Real-time availability snapshot (not historical data)
 * - "Routing" = Optimal path selection based on cost, speed, liquidity
 * - "Execution Quality" = Cost + latency + certainty of settlement
 * 
 * OptimaGlobal.ai - Powered by Optima Global Financial and Optima International
 * Built on Unykorn L1 Infrastructure (ChainID 1337)
 */
contract LiquidityRouter is AccessControl, ReentrancyGuard {
    bytes32 public constant ROUTER_ADMIN_ROLE = keccak256("ROUTER_ADMIN_ROLE");
    bytes32 public constant LIQUIDITY_PROVIDER_ROLE = keccak256("LIQUIDITY_PROVIDER_ROLE");

    // Rail types
    enum Rail {
        BLOCKCHAIN,  // On-chain settlement (instant, atomic)
        SWIFT,       // Cross-border bank wire (T+1 to T+3)
        FEDWIRE,     // US domestic wire (same-day)
        CUSTODIAN    // RWA custodian transfer (T+0 to T+1)
    }

    // Liquidity pool structure
    struct LiquidityPool {
        Rail rail;
        address asset;
        uint256 available;        // Current liquidity available
        uint256 reserved;         // Amount reserved for pending settlements
        uint256 costBps;          // Cost in basis points (100 = 1%)
        uint256 avgSettlementTime; // Average settlement time in seconds
        bool active;
        uint256 lastUpdated;
    }

    // Route option structure
    struct RouteOption {
        Rail rail;
        uint256 liquidityAvailable;
        uint256 costBps;
        uint256 estimatedSettlementTime; // seconds
        uint256 executionScore; // Higher is better (cost + speed + liquidity)
        bool feasible;
    }

    // Settlement route (may include multiple rails for split execution)
    struct SettlementRoute {
        RouteSegment[] segments;
        uint256 totalCostBps;
        uint256 maxSettlementTime;
        uint256 totalScore;
    }

    struct RouteSegment {
        Rail rail;
        uint256 amount;
        uint256 costBps;
        uint256 estimatedTime;
    }

    // Storage
    mapping(bytes32 => LiquidityPool) public liquidityPools; // poolId => LiquidityPool
    mapping(address => mapping(Rail => bytes32[])) public assetPools; // asset => rail => poolIds
    bytes32[] public allPoolIds;

    // Routing parameters
    uint256 public maxRouteSegments = 3; // Max rails per settlement
    uint256 public minLiquidityThreshold = 10000e18; // Minimum liquidity per pool
    
    // Weighting factors for execution score (total must = 100)
    uint256 public costWeight = 40;      // 40% weight on cost
    uint256 public speedWeight = 35;     // 35% weight on settlement speed
    uint256 public liquidityWeight = 25; // 25% weight on liquidity depth

    // Events
    event LiquidityPoolCreated(bytes32 indexed poolId, Rail indexed rail, address indexed asset);
    event LiquidityUpdated(bytes32 indexed poolId, uint256 available, uint256 reserved);
    event RouteCalculated(
        address indexed asset,
        uint256 amount,
        Rail[] rails,
        uint256 totalCostBps,
        uint256 maxSettlementTime
    );
    event RoutingParametersUpdated(uint256 costWeight, uint256 speedWeight, uint256 liquidityWeight);

    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ROUTER_ADMIN_ROLE, admin);
        _grantRole(LIQUIDITY_PROVIDER_ROLE, admin);
    }

    // ========== LIQUIDITY POOL MANAGEMENT ==========

    /**
     * @notice Create new liquidity pool for specific rail and asset
     * @param poolId Unique identifier (hash of rail + asset + provider)
     * @param rail Settlement rail type
     * @param asset Asset address
     * @param available Initial liquidity amount
     * @param costBps Cost in basis points
     * @param avgSettlementTime Average settlement time in seconds
     */
    function createPool(
        bytes32 poolId,
        Rail rail,
        address asset,
        uint256 available,
        uint256 costBps,
        uint256 avgSettlementTime
    ) external onlyRole(LIQUIDITY_PROVIDER_ROLE) {
        require(liquidityPools[poolId].lastUpdated == 0, "Pool already exists");
        require(available >= minLiquidityThreshold, "Below minimum liquidity");

        liquidityPools[poolId] = LiquidityPool({
            rail: rail,
            asset: asset,
            available: available,
            reserved: 0,
            costBps: costBps,
            avgSettlementTime: avgSettlementTime,
            active: true,
            lastUpdated: block.timestamp
        });

        assetPools[asset][rail].push(poolId);
        allPoolIds.push(poolId);

        emit LiquidityPoolCreated(poolId, rail, asset);
    }

    /**
     * @notice Update liquidity pool availability
     * @param poolId Pool identifier
     * @param available New available amount
     * @param reserved New reserved amount
     */
    function updateLiquidity(
        bytes32 poolId,
        uint256 available,
        uint256 reserved
    ) external onlyRole(LIQUIDITY_PROVIDER_ROLE) {
        require(liquidityPools[poolId].lastUpdated != 0, "Pool does not exist");

        liquidityPools[poolId].available = available;
        liquidityPools[poolId].reserved = reserved;
        liquidityPools[poolId].lastUpdated = block.timestamp;

        emit LiquidityUpdated(poolId, available, reserved);
    }

    /**
     * @notice Update pool cost and settlement time
     */
    function updatePoolParameters(
        bytes32 poolId,
        uint256 costBps,
        uint256 avgSettlementTime
    ) external onlyRole(LIQUIDITY_PROVIDER_ROLE) {
        require(liquidityPools[poolId].lastUpdated != 0, "Pool does not exist");

        liquidityPools[poolId].costBps = costBps;
        liquidityPools[poolId].avgSettlementTime = avgSettlementTime;
        liquidityPools[poolId].lastUpdated = block.timestamp;
    }

    /**
     * @notice Activate/deactivate pool
     */
    function setPoolActive(bytes32 poolId, bool active) external onlyRole(ROUTER_ADMIN_ROLE) {
        require(liquidityPools[poolId].lastUpdated != 0, "Pool does not exist");
        liquidityPools[poolId].active = active;
    }

    // ========== ROUTE CALCULATION ==========

    /**
     * @notice Calculate optimal settlement route for given amount and asset
     * @param asset Asset to settle
     * @param amount Amount to settle
     * @param allowedRails Array of rails that can be used (empty = all allowed)
     * @return route Optimal settlement route with segments
     */
    function calculateRoute(
        address asset,
        uint256 amount,
        Rail[] memory allowedRails
    ) external view returns (SettlementRoute memory route) {
        require(amount > 0, "Amount must be positive");

        // Get all route options
        RouteOption[] memory options = _getRouteOptions(asset, amount, allowedRails);
        require(options.length > 0, "No feasible routes available");

        // Sort options by execution score (descending)
        options = _sortRouteOptions(options);

        // Build optimal route (may use multiple rails)
        route = _buildOptimalRoute(asset, amount, options);

        return route;
    }

    /**
     * @notice Get all route options for asset and amount
     */
    function _getRouteOptions(
        address asset,
        uint256 amount,
        Rail[] memory allowedRails
    ) internal view returns (RouteOption[] memory) {
        // If no rails specified, check all rails
        Rail[] memory railsToCheck = allowedRails.length > 0 
            ? allowedRails 
            : _getAllRails();

        RouteOption[] memory options = new RouteOption[](railsToCheck.length);
        uint256 optionCount = 0;

        for (uint256 i = 0; i < railsToCheck.length; i++) {
            Rail rail = railsToCheck[i];
            
            // Get total liquidity for this rail
            (uint256 totalLiquidity, uint256 avgCostBps, uint256 avgTime) = 
                _getAggregatedLiquidity(asset, rail);

            if (totalLiquidity == 0) continue;

            // Calculate execution score
            uint256 score = _calculateExecutionScore(
                amount,
                totalLiquidity,
                avgCostBps,
                avgTime
            );

            options[optionCount] = RouteOption({
                rail: rail,
                liquidityAvailable: totalLiquidity,
                costBps: avgCostBps,
                estimatedSettlementTime: avgTime,
                executionScore: score,
                feasible: totalLiquidity >= amount
            });
            optionCount++;
        }

        // Trim array to actual size
        RouteOption[] memory result = new RouteOption[](optionCount);
        for (uint256 i = 0; i < optionCount; i++) {
            result[i] = options[i];
        }

        return result;
    }

    /**
     * @notice Get aggregated liquidity across all pools for asset and rail
     */
    function _getAggregatedLiquidity(
        address asset,
        Rail rail
    ) internal view returns (uint256 totalLiquidity, uint256 avgCostBps, uint256 avgTime) {
        bytes32[] memory poolIds = assetPools[asset][rail];
        
        uint256 totalCost = 0;
        uint256 totalTime = 0;
        uint256 activePoolCount = 0;

        for (uint256 i = 0; i < poolIds.length; i++) {
            LiquidityPool memory pool = liquidityPools[poolIds[i]];
            if (!pool.active) continue;

            totalLiquidity += pool.available;
            totalCost += pool.costBps;
            totalTime += pool.avgSettlementTime;
            activePoolCount++;
        }

        if (activePoolCount > 0) {
            avgCostBps = totalCost / activePoolCount;
            avgTime = totalTime / activePoolCount;
        }
    }

    /**
     * @notice Calculate execution score for route option
     * @dev Higher score = better execution quality
     */
    function _calculateExecutionScore(
        uint256 amount,
        uint256 availableLiquidity,
        uint256 costBps,
        uint256 settlementTime
    ) internal view returns (uint256 score) {
        // Liquidity score: 100 if fully covered, proportional if partial
        uint256 liquidityScore = availableLiquidity >= amount 
            ? 100 
            : (availableLiquidity * 100) / amount;

        // Cost score: inverse of cost (lower cost = higher score)
        // Assume max cost is 500 bps (5%)
        uint256 costScore = costBps >= 500 ? 0 : ((500 - costBps) * 100) / 500;

        // Speed score: inverse of time (faster = higher score)
        // Assume max time is 3 days (259200 seconds)
        uint256 speedScore = settlementTime >= 259200 ? 0 : ((259200 - settlementTime) * 100) / 259200;

        // Weighted average
        score = (liquidityScore * liquidityWeight + 
                 costScore * costWeight + 
                 speedScore * speedWeight) / 100;
    }

    /**
     * @notice Sort route options by execution score (descending)
     */
    function _sortRouteOptions(
        RouteOption[] memory options
    ) internal pure returns (RouteOption[] memory) {
        // Simple bubble sort (acceptable for small arrays)
        uint256 n = options.length;
        for (uint256 i = 0; i < n - 1; i++) {
            for (uint256 j = 0; j < n - i - 1; j++) {
                if (options[j].executionScore < options[j + 1].executionScore) {
                    RouteOption memory temp = options[j];
                    options[j] = options[j + 1];
                    options[j + 1] = temp;
                }
            }
        }
        return options;
    }

    /**
     * @notice Build optimal route (may split across multiple rails)
     */
    function _buildOptimalRoute(
        address /* asset */,
        uint256 amount,
        RouteOption[] memory options
    ) internal view returns (SettlementRoute memory route) {
        RouteSegment[] memory segments = new RouteSegment[](maxRouteSegments);
        uint256 segmentCount = 0;
        uint256 remainingAmount = amount;
        uint256 totalCost = 0;
        uint256 maxTime = 0;
        uint256 totalScore = 0;

        // Greedy allocation: use best rails first
        for (uint256 i = 0; i < options.length && remainingAmount > 0 && segmentCount < maxRouteSegments; i++) {
            RouteOption memory option = options[i];
            
            uint256 segmentAmount = remainingAmount > option.liquidityAvailable 
                ? option.liquidityAvailable 
                : remainingAmount;

            segments[segmentCount] = RouteSegment({
                rail: option.rail,
                amount: segmentAmount,
                costBps: option.costBps,
                estimatedTime: option.estimatedSettlementTime
            });

            totalCost += (segmentAmount * option.costBps) / 10000;
            if (option.estimatedSettlementTime > maxTime) {
                maxTime = option.estimatedSettlementTime;
            }
            totalScore += option.executionScore;
            
            remainingAmount -= segmentAmount;
            segmentCount++;
        }

        require(remainingAmount == 0, "Insufficient liquidity across all rails");

        // Trim segments array
        route.segments = new RouteSegment[](segmentCount);
        for (uint256 i = 0; i < segmentCount; i++) {
            route.segments[i] = segments[i];
        }
        
        route.totalCostBps = segmentCount > 0 ? (totalCost * 10000) / amount : 0;
        route.maxSettlementTime = maxTime;
        route.totalScore = totalScore / segmentCount;
    }

    // ========== ADMIN FUNCTIONS ==========

    /**
     * @notice Update routing parameters
     */
    function updateRoutingParameters(
        uint256 _costWeight,
        uint256 _speedWeight,
        uint256 _liquidityWeight
    ) external onlyRole(ROUTER_ADMIN_ROLE) {
        require(_costWeight + _speedWeight + _liquidityWeight == 100, "Weights must sum to 100");
        
        costWeight = _costWeight;
        speedWeight = _speedWeight;
        liquidityWeight = _liquidityWeight;

        emit RoutingParametersUpdated(_costWeight, _speedWeight, _liquidityWeight);
    }

    /**
     * @notice Update max route segments
     */
    function setMaxRouteSegments(uint256 _maxRouteSegments) external onlyRole(ROUTER_ADMIN_ROLE) {
        require(_maxRouteSegments > 0 && _maxRouteSegments <= 5, "Invalid max segments");
        maxRouteSegments = _maxRouteSegments;
    }

    /**
     * @notice Update minimum liquidity threshold
     */
    function setMinLiquidityThreshold(uint256 _threshold) external onlyRole(ROUTER_ADMIN_ROLE) {
        minLiquidityThreshold = _threshold;
    }

    // ========== VIEW FUNCTIONS ==========

    function getPool(bytes32 poolId) external view returns (LiquidityPool memory) {
        return liquidityPools[poolId];
    }

    function getAssetPools(address asset, Rail rail) external view returns (bytes32[] memory) {
        return assetPools[asset][rail];
    }

    function getAllPoolIds() external view returns (bytes32[] memory) {
        return allPoolIds;
    }

    function _getAllRails() internal pure returns (Rail[] memory) {
        Rail[] memory rails = new Rail[](4);
        rails[0] = Rail.BLOCKCHAIN;
        rails[1] = Rail.SWIFT;
        rails[2] = Rail.FEDWIRE;
        rails[3] = Rail.CUSTODIAN;
        return rails;
    }
}
