// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title RevenueRouter
 * @notice Core revenue routing contract for TLD franchise economy.
 * Routes payments to: Protocol, TLD Master, Validator Pool, Operator.
 * Configurable split percentages per franchise.
 */
contract RevenueRouter is AccessControl, ReentrancyGuard {
    using SafeERC20 for IERC20;

    bytes32 public constant ROUTER_ADMIN_ROLE = keccak256("ROUTER_ADMIN_ROLE");
    
    // Split configuration (basis points, 10000 = 100%)
    struct SplitConfig {
        uint256 protocolBps;   // Default: 1000 (10%)
        uint256 tldMasterBps;  // Default: 500 (5%)
        uint256 validatorBps;  // Default: 500 (5%)
        uint256 operatorBps;   // Default: 8000 (80%)
    }
    
    // Revenue recipients
    struct Recipients {
        address protocol;
        address tldMaster;
        address validatorPool;
        address operator;
    }
    
    // Franchise-specific routing
    struct RouteConfig {
        SplitConfig splits;
        Recipients recipients;
        bool active;
    }
    
    // State
    mapping(uint256 => RouteConfig) public franchiseRoutes; // franchiseId => config
    SplitConfig public defaultSplits;
    address public protocolTreasury;
    address public validatorRewardsPool;
    
    // Payment token (UnyUSD)
    IERC20 public paymentToken;
    
    // Events
    event RouteConfigured(
        uint256 indexed franchiseId,
        address protocol,
        address tldMaster,
        address validatorPool,
        address operator
    );
    
    event RevenueRouted(
        uint256 indexed franchiseId,
        uint256 totalAmount,
        uint256 protocolAmount,
        uint256 tldMasterAmount,
        uint256 validatorAmount,
        uint256 operatorAmount
    );
    
    event DefaultSplitsUpdated(
        uint256 protocolBps,
        uint256 tldMasterBps,
        uint256 validatorBps,
        uint256 operatorBps
    );
    
    constructor(
        address _paymentToken,
        address _protocolTreasury,
        address _validatorRewardsPool
    ) {
        require(_paymentToken != address(0), "Invalid payment token");
        require(_protocolTreasury != address(0), "Invalid protocol treasury");
        require(_validatorRewardsPool != address(0), "Invalid validator pool");
        
        paymentToken = IERC20(_paymentToken);
        protocolTreasury = _protocolTreasury;
        validatorRewardsPool = _validatorRewardsPool;
        
        // Set default splits: 10% / 5% / 5% / 80%
        defaultSplits = SplitConfig({
            protocolBps: 1000,
            tldMasterBps: 500,
            validatorBps: 500,
            operatorBps: 8000
        });
        
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ROUTER_ADMIN_ROLE, msg.sender);
    }
    
    /**
     * @notice Configure routing for a franchise
     */
    function configureRoute(
        uint256 franchiseId,
        address tldMaster,
        address operator,
        SplitConfig memory customSplits
    ) external onlyRole(ROUTER_ADMIN_ROLE) {
        require(tldMaster != address(0), "Invalid TLD master");
        require(operator != address(0), "Invalid operator");
        
        // Validate splits total to 10000 bps (100%)
        uint256 total = customSplits.protocolBps + 
                       customSplits.tldMasterBps + 
                       customSplits.validatorBps + 
                       customSplits.operatorBps;
        require(total == 10000, "Splits must total 100%");
        
        franchiseRoutes[franchiseId] = RouteConfig({
            splits: customSplits,
            recipients: Recipients({
                protocol: protocolTreasury,
                tldMaster: tldMaster,
                validatorPool: validatorRewardsPool,
                operator: operator
            }),
            active: true
        });
        
        emit RouteConfigured(
            franchiseId,
            protocolTreasury,
            tldMaster,
            validatorRewardsPool,
            operator
        );
    }
    
    /**
     * @notice Route payment for a franchise using configured splits
     */
    function routePayment(
        uint256 franchiseId,
        uint256 amount
    ) external nonReentrant returns (bool) {
        require(amount > 0, "Amount must be > 0");
        
        RouteConfig memory route = franchiseRoutes[franchiseId];
        require(route.active, "Route not configured");
        
        // Transfer total amount from sender
        paymentToken.safeTransferFrom(msg.sender, address(this), amount);
        
        // Calculate splits
        uint256 protocolAmount = (amount * route.splits.protocolBps) / 10000;
        uint256 tldMasterAmount = (amount * route.splits.tldMasterBps) / 10000;
        uint256 validatorAmount = (amount * route.splits.validatorBps) / 10000;
        uint256 operatorAmount = (amount * route.splits.operatorBps) / 10000;
        
        // Route to recipients
        if (protocolAmount > 0) {
            paymentToken.safeTransfer(route.recipients.protocol, protocolAmount);
        }
        if (tldMasterAmount > 0) {
            paymentToken.safeTransfer(route.recipients.tldMaster, tldMasterAmount);
        }
        if (validatorAmount > 0) {
            paymentToken.safeTransfer(route.recipients.validatorPool, validatorAmount);
        }
        if (operatorAmount > 0) {
            paymentToken.safeTransfer(route.recipients.operator, operatorAmount);
        }
        
        emit RevenueRouted(
            franchiseId,
            amount,
            protocolAmount,
            tldMasterAmount,
            validatorAmount,
            operatorAmount
        );
        
        return true;
    }
    
    /**
     * @notice Update default split percentages
     */
    function updateDefaultSplits(
        uint256 protocolBps,
        uint256 tldMasterBps,
        uint256 validatorBps,
        uint256 operatorBps
    ) external onlyRole(ROUTER_ADMIN_ROLE) {
        require(
            protocolBps + tldMasterBps + validatorBps + operatorBps == 10000,
            "Splits must total 100%"
        );
        
        defaultSplits = SplitConfig({
            protocolBps: protocolBps,
            tldMasterBps: tldMasterBps,
            validatorBps: validatorBps,
            operatorBps: operatorBps
        });
        
        emit DefaultSplitsUpdated(protocolBps, tldMasterBps, validatorBps, operatorBps);
    }
    
    /**
     * @notice Update operator for a franchise
     */
    function updateOperator(
        uint256 franchiseId,
        address newOperator
    ) external onlyRole(ROUTER_ADMIN_ROLE) {
        require(newOperator != address(0), "Invalid operator");
        require(franchiseRoutes[franchiseId].active, "Route not configured");
        
        franchiseRoutes[franchiseId].recipients.operator = newOperator;
    }
    
    /**
     * @notice Update TLD master for a franchise
     */
    function updateTldMaster(
        uint256 franchiseId,
        address newTldMaster
    ) external onlyRole(ROUTER_ADMIN_ROLE) {
        require(newTldMaster != address(0), "Invalid TLD master");
        require(franchiseRoutes[franchiseId].active, "Route not configured");
        
        franchiseRoutes[franchiseId].recipients.tldMaster = newTldMaster;
    }
    
    /**
     * @notice Deactivate a route (emergency)
     */
    function deactivateRoute(uint256 franchiseId) external onlyRole(ROUTER_ADMIN_ROLE) {
        franchiseRoutes[franchiseId].active = false;
    }
    
    /**
     * @notice Get route configuration
     */
    function getRoute(uint256 franchiseId) external view returns (
        SplitConfig memory splits,
        Recipients memory recipients,
        bool active
    ) {
        RouteConfig memory route = franchiseRoutes[franchiseId];
        return (route.splits, route.recipients, route.active);
    }
    
    /**
     * @notice Calculate split amounts for a payment
     */
    function calculateSplits(
        uint256 franchiseId,
        uint256 amount
    ) external view returns (
        uint256 protocolAmount,
        uint256 tldMasterAmount,
        uint256 validatorAmount,
        uint256 operatorAmount
    ) {
        RouteConfig memory route = franchiseRoutes[franchiseId];
        require(route.active, "Route not configured");
        
        protocolAmount = (amount * route.splits.protocolBps) / 10000;
        tldMasterAmount = (amount * route.splits.tldMasterBps) / 10000;
        validatorAmount = (amount * route.splits.validatorBps) / 10000;
        operatorAmount = (amount * route.splits.operatorBps) / 10000;
    }
}
