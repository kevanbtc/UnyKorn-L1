// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./RevenueRouter.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

/**
 * @title FranchiseAgreement
 * @notice Franchise-specific agreement contract that wraps RevenueRouter
 * with additional franchise terms and conditions.
 * 
 * Represents the on-chain agreement between:
 * - Protocol (Unykorn)
 * - TLD Master (industry vertical owner)
 * - Franchise Operator (regional business owner)
 * - Validator Network (infrastructure providers)
 */
contract FranchiseAgreement is AccessControl, ReentrancyGuard {
    
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    bytes32 public constant PROTOCOL_ROLE = keccak256("PROTOCOL_ROLE");
    
    // Agreement terms
    struct Terms {
        uint256 franchiseId;
        uint256 tldId;
        string region;
        string industry;
        uint256 franchisePrice;      // One-time acquisition cost
        uint256 minimumMonthlyYield; // Minimum expected performance
        uint256 agreementStart;
        uint256 agreementEnd;        // 0 = perpetual
        bool active;
    }
    
    // Performance tracking
    struct Performance {
        uint256 totalVolumeProcessed;
        uint256 totalRevenueGenerated;
        uint256 operatorPayouts;
        uint256 lastPaymentTimestamp;
        uint256 paymentsCount;
        bool inGoodStanding;
    }
    
    Terms public terms;
    Performance public performance;
    RevenueRouter public revenueRouter;
    
    // Events
    event AgreementActivated(uint256 franchiseId, address operator, uint256 timestamp);
    event PaymentProcessed(uint256 amount, uint256 timestamp);
    event PerformanceReviewed(bool inGoodStanding, uint256 totalRevenue);
    event AgreementTerminated(string reason, uint256 timestamp);
    
    constructor(
        address _revenueRouter,
        uint256 _franchiseId,
        uint256 _tldId,
        string memory _region,
        string memory _industry,
        uint256 _franchisePrice,
        uint256 _minimumMonthlyYield,
        address _operator
    ) {
        require(_revenueRouter != address(0), "Invalid router");
        require(_operator != address(0), "Invalid operator");
        
        revenueRouter = RevenueRouter(_revenueRouter);
        
        terms = Terms({
            franchiseId: _franchiseId,
            tldId: _tldId,
            region: _region,
            industry: _industry,
            franchisePrice: _franchisePrice,
            minimumMonthlyYield: _minimumMonthlyYield,
            agreementStart: block.timestamp,
            agreementEnd: 0, // Perpetual by default
            active: true
        });
        
        performance = Performance({
            totalVolumeProcessed: 0,
            totalRevenueGenerated: 0,
            operatorPayouts: 0,
            lastPaymentTimestamp: 0,
            paymentsCount: 0,
            inGoodStanding: true
        });
        
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(PROTOCOL_ROLE, msg.sender);
        _grantRole(OPERATOR_ROLE, _operator);
        
        emit AgreementActivated(_franchiseId, _operator, block.timestamp);
    }
    
    /**
     * @notice Process a franchise payment through the revenue router
     */
    function processPayment(uint256 amount) external nonReentrant onlyRole(OPERATOR_ROLE) {
        require(terms.active, "Agreement not active");
        require(amount > 0, "Amount must be > 0");
        
        // Route payment through RevenueRouter
        bool success = revenueRouter.routePayment(terms.franchiseId, amount);
        require(success, "Payment routing failed");
        
        // Calculate operator share for performance tracking
        (,, uint256 operatorAmount) = revenueRouter.calculateSplits(terms.franchiseId, amount);
        
        // Update performance metrics
        performance.totalVolumeProcessed += amount;
        performance.totalRevenueGenerated += amount;
        performance.operatorPayouts += operatorAmount;
        performance.lastPaymentTimestamp = block.timestamp;
        performance.paymentsCount++;
        
        emit PaymentProcessed(amount, block.timestamp);
    }
    
    /**
     * @notice Review franchise performance and standing
     */
    function reviewPerformance() external onlyRole(PROTOCOL_ROLE) {
        uint256 monthsSinceStart = (block.timestamp - terms.agreementStart) / 30 days;
        
        if (monthsSinceStart > 0) {
            uint256 expectedRevenue = terms.minimumMonthlyYield * monthsSinceStart;
            performance.inGoodStanding = performance.totalRevenueGenerated >= expectedRevenue;
        }
        
        emit PerformanceReviewed(performance.inGoodStanding, performance.totalRevenueGenerated);
    }
    
    /**
     * @notice Terminate agreement (protocol only)
     */
    function terminateAgreement(string memory reason) external onlyRole(PROTOCOL_ROLE) {
        terms.active = false;
        emit AgreementTerminated(reason, block.timestamp);
    }
    
    /**
     * @notice Update operator
     */
    function updateOperator(address newOperator) external onlyRole(PROTOCOL_ROLE) {
        require(newOperator != address(0), "Invalid operator");
        
        // Revoke old operator role (get current operator first)
        address currentOperator = _getCurrentOperator();
        if (currentOperator != address(0)) {
            _revokeRole(OPERATOR_ROLE, currentOperator);
        }
        
        // Grant to new operator
        _grantRole(OPERATOR_ROLE, newOperator);
        
        // Update router configuration
        revenueRouter.updateOperator(terms.franchiseId, newOperator);
    }
    
    /**
     * @notice Get agreement details
     */
    function getAgreement() external view returns (
        Terms memory agreementTerms,
        Performance memory performanceMetrics
    ) {
        return (terms, performance);
    }
    
    /**
     * @notice Check if agreement is in good standing
     */
    function isInGoodStanding() external view returns (bool) {
        return terms.active && performance.inGoodStanding;
    }
    
    /**
     * Internal helper to get current operator
     */
    function _getCurrentOperator() internal view returns (address) {
        // This is a simplified version - in production you'd track this more explicitly
        return address(0); // Placeholder
    }
}
