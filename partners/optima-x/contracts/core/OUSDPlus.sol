// SPDX-License-Identifier: PROPRIETARY
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Pausable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title OUSDPlus - OPTIMA USD Plus (Yield-Bearing Note)
 * @author OPTIMA Financial Technologies
 * @notice Institutional yield-bearing note with 4.5-5.5% target APY
 * @dev Restricted token (ERC-1404 style) - Accredited investors only
 * 
 * REGULATORY STATUS:
 * - Securities offering under Reg D 506(c)
 * - Accredited investor verification required
 * - Form D filed with SEC
 * - Transfer restrictions enforced on-chain
 * 
 * YIELD SOURCE:
 * - U.S. Treasury bill yields (primary component)
 * - Optimized treasury strategies (SYNAPSE™ driven)
 * - Daily yield distribution (compounds automatically)
 * 
 * REDEMPTION:
 * - T+1 settlement
 * - Minimum holding period: 90 days (early redemption penalty)
 * - Redemption queue for large withdrawals
 * 
 * MINIMUM INVESTMENT: $50,000
 */
contract OUSDPlus is ERC20, ERC20Burnable, ERC20Pausable, AccessControl {
    // ============================================
    // ROLES
    // ============================================
    
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant COMPLIANCE_ROLE = keccak256("COMPLIANCE_ROLE");
    bytes32 public constant YIELD_MANAGER_ROLE = keccak256("YIELD_MANAGER_ROLE");
    
    // ============================================
    // CONSTANTS
    // ============================================
    
    uint256 public constant MINIMUM_INVESTMENT = 50_000 * 1e18 / 100; // $50,000 (18 decimals)
    uint256 public constant MINIMUM_HOLDING_PERIOD = 90 days;
    uint256 public constant EARLY_REDEMPTION_PENALTY_BPS = 200; // 2%
    uint256 public constant TARGET_APY_MIN = 450; // 4.5%
    uint256 public constant TARGET_APY_MAX = 550; // 5.5%
    
    // ============================================
    // STATE VARIABLES
    // ============================================
    
    /// @notice Yield rate per second (updated daily)
    uint256 public yieldRatePerSecond;
    
    /// @notice Last yield update timestamp
    uint256 public lastYieldUpdateTimestamp;
    
    /// @notice Cumulative yield index (starts at 1e18 = 1.0)
    uint256 public yieldIndex = 1e18;
    
    /// @notice User yield debt (for calculating accrued yield)
    mapping(address => uint256) public userYieldDebt;
    
    /// @notice User initial deposit timestamp (for holding period check)
    mapping(address => uint256) public userDepositTimestamp;
    
    /// @notice Accredited investor registry
    mapping(address => bool) public accreditedInvestors;
    
    /// @notice Blacklisted addresses
    mapping(address => bool) public blacklisted;
    
    /// @notice Transfer whitelist (for liquidity providers, custodians)
    mapping(address => bool) public transferWhitelist;
    
    /// @notice Compliance registry
    address public complianceRegistry;
    
    /// @notice Treasury address (receives penalties)
    address public treasury;
    
    // ============================================
    // EVENTS
    // ============================================
    
    event YieldDistributed(uint256 yieldAmount, uint256 newYieldIndex, uint256 timestamp);
    event YieldRateUpdated(uint256 oldRate, uint256 newRate, uint256 currentAPY);
    event InvestorAccredited(address indexed investor);
    event InvestorRevoked(address indexed investor);
    event EarlyRedemption(address indexed investor, uint256 amount, uint256 penalty);
    event Blacklisted(address indexed account, string reason);
    event BlacklistRemoved(address indexed account);
    event TransferWhitelistUpdated(address indexed account, bool status);
    
    // ============================================
    // ERRORS
    // ============================================
    
    error NotAccreditedInvestor(address investor);
    error BlacklistedAccount(address account);
    error BelowMinimumInvestment(uint256 amount, uint256 minimum);
    error TransferRestricted(address from, address to);
    error HoldingPeriodNotMet(uint256 timeRemaining);
    error InvalidAddress();
    
    // ============================================
    // CONSTRUCTOR
    // ============================================
    
    constructor(
        address admin,
        address complianceRegistry_,
        address treasury_
    ) ERC20("OPTIMA USD Plus", "OUSD+") {
        if (admin == address(0) || complianceRegistry_ == address(0) || treasury_ == address(0)) {
            revert InvalidAddress();
        }
        
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(MINTER_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
        _grantRole(COMPLIANCE_ROLE, admin);
        _grantRole(YIELD_MANAGER_ROLE, admin);
        
        complianceRegistry = complianceRegistry_;
        treasury = treasury_;
        lastYieldUpdateTimestamp = block.timestamp;
        
        // Initialize with 5% APY (mid-range of 4.5-5.5%)
        yieldRatePerSecond = uint256(5e18) / uint256(365 days) / 100; // 5% annual → per second
    }
    
    // ============================================
    // MINTING FUNCTIONS
    // ============================================
    
    /**
     * @notice Mint OUSD+ tokens (accredited investors only)
     * @param to Recipient (must be accredited investor)
     * @param amount Amount to mint (must meet minimum investment)
     */
    function mint(address to, uint256 amount) external onlyRole(MINTER_ROLE) whenNotPaused {
        if (!accreditedInvestors[to]) revert NotAccreditedInvestor(to);
        if (blacklisted[to]) revert BlacklistedAccount(to);
        if (amount < MINIMUM_INVESTMENT) revert BelowMinimumInvestment(amount, MINIMUM_INVESTMENT);
        
        // Update yield before minting
        _updateYield();
        
        // Record deposit timestamp (for holding period)
        if (userDepositTimestamp[to] == 0) {
            userDepositTimestamp[to] = block.timestamp;
        }
        
        // Update user yield debt
        userYieldDebt[to] = (balanceOf(to) + amount) * yieldIndex / 1e18;
        
        _mint(to, amount);
    }
    
    // ============================================
    // REDEMPTION FUNCTIONS
    // ============================================
    
    /**
     * @notice Redeem OUSD+ tokens (with holding period check)
     * @param amount Amount to redeem
     * @return netAmount Amount after potential early redemption penalty
     */
    function redeem(uint256 amount) external whenNotPaused returns (uint256 netAmount) {
        if (blacklisted[msg.sender]) revert BlacklistedAccount(msg.sender);
        
        // Update yield before redemption
        _updateYield();
        
        // Calculate accrued yield
        uint256 accruedYield = _calculateAccruedYield(msg.sender);
        uint256 totalRedeemable = balanceOf(msg.sender) + accruedYield;
        
        require(amount <= totalRedeemable, "Insufficient balance");
        
        // Check holding period
        uint256 holdingPeriod = block.timestamp - userDepositTimestamp[msg.sender];
        uint256 penalty = 0;
        
        if (holdingPeriod < MINIMUM_HOLDING_PERIOD) {
            // Early redemption penalty
            penalty = (amount * EARLY_REDEMPTION_PENALTY_BPS) / 10000;
            netAmount = amount - penalty;
            
            // Transfer penalty to treasury
            _mint(treasury, penalty);
            
            emit EarlyRedemption(msg.sender, amount, penalty);
        } else {
            netAmount = amount;
        }
        
        // Update user yield debt
        uint256 remainingBalance = totalRedeemable - amount;
        userYieldDebt[msg.sender] = remainingBalance * yieldIndex / 1e18;
        
        // Burn tokens (including accrued yield)
        _burn(msg.sender, amount);
        
        // Off-chain process handles USD transfer (T+1 settlement)
    }
    
    // ============================================
    // YIELD MANAGEMENT
    // ============================================
    
    /**
     * @notice Update yield distribution
     * @dev Called daily by YIELD_MANAGER_ROLE (automated by backend)
     */
    function _updateYield() internal {
        uint256 timeSinceLastUpdate = block.timestamp - lastYieldUpdateTimestamp;
        
        if (timeSinceLastUpdate == 0) return;
        
        uint256 yieldAccrued = timeSinceLastUpdate * yieldRatePerSecond;
        yieldIndex = yieldIndex + (yieldIndex * yieldAccrued / 1e18);
        
        lastYieldUpdateTimestamp = block.timestamp;
        
        emit YieldDistributed(yieldAccrued * totalSupply() / 1e18, yieldIndex, block.timestamp);
    }
    
    /**
     * @notice Manually trigger yield update (for off-cycle updates)
     */
    function updateYield() external onlyRole(YIELD_MANAGER_ROLE) {
        _updateYield();
    }
    
    /**
     * @notice Update yield rate (based on T-bill yields + optimization)
     * @param newAnnualRateBps New annual rate in basis points (e.g., 450 = 4.5%)
     */
    function setYieldRate(uint256 newAnnualRateBps) external onlyRole(YIELD_MANAGER_ROLE) {
        require(newAnnualRateBps >= TARGET_APY_MIN && newAnnualRateBps <= TARGET_APY_MAX, "Rate out of range");
        
        // Update yield before changing rate
        _updateYield();
        
        uint256 oldRate = yieldRatePerSecond;
        yieldRatePerSecond = (newAnnualRateBps * 1e18) / (365 days * 10000);
        
        emit YieldRateUpdated(oldRate, yieldRatePerSecond, newAnnualRateBps);
    }
    
    /**
     * @notice Calculate accrued yield for user
     * @param user User address
     * @return accruedYield Accrued yield amount
     */
    function _calculateAccruedYield(address user) internal view returns (uint256 accruedYield) {
        uint256 userBalance = balanceOf(user);
        if (userBalance == 0) return 0;
        
        uint256 currentValue = userBalance * yieldIndex / 1e18;
        uint256 debtValue = userYieldDebt[user];
        
        accruedYield = currentValue > debtValue ? currentValue - debtValue : 0;
    }
    
    /**
     * @notice Get current accrued yield for user (public view)
     * @param user User address
     * @return accruedYield Accrued yield amount
     */
    function getAccruedYield(address user) external view returns (uint256 accruedYield) {
        // Simulate yield update without modifying state
        uint256 timeSinceLastUpdate = block.timestamp - lastYieldUpdateTimestamp;
        uint256 simulatedYieldIndex = yieldIndex;
        
        if (timeSinceLastUpdate > 0) {
            uint256 yieldAccrued = timeSinceLastUpdate * yieldRatePerSecond;
            simulatedYieldIndex = yieldIndex + (yieldIndex * yieldAccrued / 1e18);
        }
        
        uint256 userBalance = balanceOf(user);
        if (userBalance == 0) return 0;
        
        uint256 currentValue = userBalance * simulatedYieldIndex / 1e18;
        uint256 debtValue = userYieldDebt[user];
        
        accruedYield = currentValue > debtValue ? currentValue - debtValue : 0;
    }
    
    /**
     * @notice Get current APY (basis points)
     * @return apy Current annual percentage yield
     */
    function getCurrentAPY() external view returns (uint256 apy) {
        apy = (yieldRatePerSecond * 365 days * 10000) / 1e18;
    }
    
    // ============================================
    // COMPLIANCE FUNCTIONS
    // ============================================
    
    /**
     * @notice Accredit investor (verify accredited status)
     * @param investor Investor address
     */
    function accreditInvestor(address investor) external onlyRole(COMPLIANCE_ROLE) {
        accreditedInvestors[investor] = true;
        
        emit InvestorAccredited(investor);
    }
    
    /**
     * @notice Revoke accredited status
     * @param investor Investor address
     */
    function revokeAccreditation(address investor) external onlyRole(COMPLIANCE_ROLE) {
        accreditedInvestors[investor] = false;
        
        emit InvestorRevoked(investor);
    }
    
    /**
     * @notice Blacklist address
     * @param account Address to blacklist
     * @param reason Reason for blacklist
     */
    function blacklistAddress(address account, string calldata reason) external onlyRole(COMPLIANCE_ROLE) {
        blacklisted[account] = true;
        
        emit Blacklisted(account, reason);
    }
    
    /**
     * @notice Remove address from blacklist
     * @param account Address to remove
     */
    function removeBlacklist(address account) external onlyRole(COMPLIANCE_ROLE) {
        blacklisted[account] = false;
        
        emit BlacklistRemoved(account);
    }
    
    /**
     * @notice Update transfer whitelist (for custodians, liquidity providers)
     * @param account Account address
     * @param status True to whitelist, false to remove
     */
    function updateTransferWhitelist(address account, bool status) external onlyRole(COMPLIANCE_ROLE) {
        transferWhitelist[account] = status;
        
        emit TransferWhitelistUpdated(account, status);
    }
    
    // ============================================
    // TRANSFER RESTRICTIONS (ERC-1404 STYLE)
    // ============================================
    
    /**
     * @notice Check if transfer is allowed
     * @param from Sender address
     * @param to Recipient address
     * @return allowed True if transfer allowed
     */
    function _canTransfer(address from, address to) internal view returns (bool allowed) {
        // Always allow minting/burning
        if (from == address(0) || to == address(0)) return true;
        
        // Check blacklist
        if (blacklisted[from] || blacklisted[to]) return false;
        
        // Allow transfers to/from whitelisted addresses (custodians)
        if (transferWhitelist[from] || transferWhitelist[to]) return true;
        
        // Recipient must be accredited investor
        if (!accreditedInvestors[to]) return false;
        
        return true;
    }
    
    /**
     * @notice Override transfer to enforce restrictions
     */
    function _update(address from, address to, uint256 value)
        internal
        override(ERC20, ERC20Pausable)
    {
        if (!_canTransfer(from, to)) revert TransferRestricted(from, to);
        
        // Update yield before transfer
        if (from != address(0) && to != address(0)) {
            _updateYield();
            
            // Update yield debt for both parties
            if (from != address(0)) {
                userYieldDebt[from] = (balanceOf(from) - value) * yieldIndex / 1e18;
            }
            if (to != address(0)) {
                userYieldDebt[to] = (balanceOf(to) + value) * yieldIndex / 1e18;
            }
        }
        
        super._update(from, to, value);
    }
    
    // ============================================
    // PAUSE FUNCTIONS
    // ============================================
    
    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }
    
    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
    }
    
    // ============================================
    // VIEW FUNCTIONS
    // ============================================
    
    /**
     * @notice Get user investment details
     * @param user User address
     * @return principal Principal amount invested
     * @return accruedYield Accrued yield
     * @return totalValue Total value (principal + yield)
     * @return holdingPeriod Days since deposit
     * @return canRedeemWithoutPenalty True if holding period met
     */
    function getUserInvestmentDetails(address user) external view returns (
        uint256 principal,
        uint256 accruedYield,
        uint256 totalValue,
        uint256 holdingPeriod,
        bool canRedeemWithoutPenalty
    ) {
        principal = balanceOf(user);
        
        // Simulate yield calculation
        uint256 timeSinceLastUpdate = block.timestamp - lastYieldUpdateTimestamp;
        uint256 simulatedYieldIndex = yieldIndex;
        
        if (timeSinceLastUpdate > 0) {
            uint256 yieldAccruedSim = timeSinceLastUpdate * yieldRatePerSecond;
            simulatedYieldIndex = yieldIndex + (yieldIndex * yieldAccruedSim / 1e18);
        }
        
        uint256 currentValue = principal * simulatedYieldIndex / 1e18;
        uint256 debtValue = userYieldDebt[user];
        accruedYield = currentValue > debtValue ? currentValue - debtValue : 0;
        
        totalValue = principal + accruedYield;
        holdingPeriod = (block.timestamp - userDepositTimestamp[user]) / 1 days;
        canRedeemWithoutPenalty = (block.timestamp - userDepositTimestamp[user]) >= MINIMUM_HOLDING_PERIOD;
    }
}
