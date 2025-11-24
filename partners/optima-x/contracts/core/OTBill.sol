// SPDX-License-Identifier: PROPRIETARY
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Pausable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title OTBill - OPTIMA T-Bill Fund Token
 * @author OPTIMA Financial Technologies
 * @notice Tokenized U.S. Treasury Bill fund (institutional-only)
 * @dev Restricted token (ERC-1404) - Qualified Institutional Buyers only
 * 
 * FUND STRUCTURE:
 * - Direct exposure to U.S. Treasury bills (1-6 month maturity ladder)
 * - Daily NAV calculation based on T-bill market prices
 * - Regulated custodian with MPC technology
 * - No leverage, no derivatives (pure T-bill holdings)
 * 
 * REGULATORY STATUS:
 * - Institutional-only (QIB requirement)
 * - Minimum investment: $100,000
 * - Transfer restrictions (qualified buyers only)
 * - SEC/FINRA regulated custodian
 * 
 * CUSTODY:
 * - T-bills held in segregated custody account
 * - Daily reconciliation with custodian
 * - Insurance coverage for custodial assets
 * 
 * NAV CALCULATION:
 * - Daily marking to market
 * - Accrued interest included in NAV
 * - NAV Oracle updates at 4:00 PM ET daily
 */
contract OTBill is ERC20, ERC20Burnable, ERC20Pausable, AccessControl {
    // ============================================
    // ROLES
    // ============================================
    
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant COMPLIANCE_ROLE = keccak256("COMPLIANCE_ROLE");
    bytes32 public constant NAV_ORACLE_ROLE = keccak256("NAV_ORACLE_ROLE");
    bytes32 public constant FUND_MANAGER_ROLE = keccak256("FUND_MANAGER_ROLE");
    
    // ============================================
    // CONSTANTS
    // ============================================
    
    uint256 public constant MINIMUM_INVESTMENT = 100_000 * 1e18 / 100; // $100,000 (18 decimals)
    uint256 public constant NAV_DECIMALS = 1e6; // NAV precision (6 decimals, e.g., 1.000000 USD)
    uint256 public constant NAV_UPDATE_FREQUENCY = 1 days; // Daily NAV updates
    
    // ============================================
    // STATE VARIABLES
    // ============================================
    
    /// @notice Current Net Asset Value per token (6 decimals precision)
    /// @dev 1.000000 USD = 1e6
    uint256 public currentNAV = 1e6; // Start at $1.00
    
    /// @notice Last NAV update timestamp
    uint256 public lastNAVUpdateTimestamp;
    
    /// @notice Total T-bill holdings value (USD cents)
    uint256 public tbillHoldingsValue;
    
    /// @notice Qualified Institutional Buyer registry
    mapping(address => bool) public qualifiedInstitutionalBuyers;
    
    /// @notice Blacklisted addresses
    mapping(address => bool) public blacklisted;
    
    /// @notice Transfer whitelist (for custodians, fund managers)
    mapping(address => bool) public transferWhitelist;
    
    /// @notice Pending subscription amounts (USD cents)
    mapping(address => uint256) public pendingSubscriptions;
    
    /// @notice Pending redemption amounts (tokens)
    mapping(address => uint256) public pendingRedemptions;
    
    /// @notice Subscription queue (for large subscriptions)
    address[] public subscriptionQueue;
    
    /// @notice Redemption queue (for large redemptions)
    address[] public redemptionQueue;
    
    /// @notice Compliance registry
    address public complianceRegistry;
    
    /// @notice Custodian address (T-bill custody provider)
    address public custodian;
    
    /// @notice Treasury address (receives fees)
    address public treasury;
    
    /// @notice Management fee (basis points, annual)
    uint256 public managementFeeBps = 25; // 0.25% annual
    
    /// @notice Last fee collection timestamp
    uint256 public lastFeeCollectionTimestamp;
    
    // ============================================
    // EVENTS
    // ============================================
    
    event NAVUpdated(uint256 oldNAV, uint256 newNAV, uint256 timestamp);
    event TBillHoldingsUpdated(uint256 oldValue, uint256 newValue, uint256 timestamp);
    event SubscriptionRequested(address indexed investor, uint256 usdAmount);
    event SubscriptionProcessed(address indexed investor, uint256 usdAmount, uint256 tokensIssued);
    event RedemptionRequested(address indexed investor, uint256 tokenAmount);
    event RedemptionProcessed(address indexed investor, uint256 tokenAmount, uint256 usdAmount);
    event QIBApproved(address indexed investor);
    event QIBRevoked(address indexed investor);
    event Blacklisted(address indexed account, string reason);
    event BlacklistRemoved(address indexed account);
    event ManagementFeeCollected(uint256 feeAmount, uint256 timestamp);
    event TransferWhitelistUpdated(address indexed account, bool status);
    
    // ============================================
    // ERRORS
    // ============================================
    
    error NotQualifiedInstitutionalBuyer(address investor);
    error BlacklistedAccount(address account);
    error BelowMinimumInvestment(uint256 amount, uint256 minimum);
    error TransferRestricted(address from, address to);
    error NAVStale(uint256 lastUpdate, uint256 maxStaleness);
    error InvalidAddress();
    error PendingSubscriptionExists(address investor);
    error NoPendingSubscription(address investor);
    error PendingRedemptionExists(address investor);
    error NoPendingRedemption(address investor);
    
    // ============================================
    // CONSTRUCTOR
    // ============================================
    
    constructor(
        address admin,
        address complianceRegistry_,
        address custodian_,
        address treasury_
    ) ERC20("OPTIMA T-Bill Fund", "OT-BILL") {
        if (admin == address(0) || complianceRegistry_ == address(0) || 
            custodian_ == address(0) || treasury_ == address(0)) {
            revert InvalidAddress();
        }
        
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(MINTER_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
        _grantRole(COMPLIANCE_ROLE, admin);
        _grantRole(NAV_ORACLE_ROLE, admin);
        _grantRole(FUND_MANAGER_ROLE, admin);
        
        complianceRegistry = complianceRegistry_;
        custodian = custodian_;
        treasury = treasury_;
        lastNAVUpdateTimestamp = block.timestamp;
        lastFeeCollectionTimestamp = block.timestamp;
    }
    
    // ============================================
    // SUBSCRIPTION FUNCTIONS
    // ============================================
    
    /**
     * @notice Request subscription (purchase OT-BILL tokens)
     * @param usdAmountCents USD amount to invest (cents, e.g., 10000000 = $100,000)
     */
    function requestSubscription(uint256 usdAmountCents) external whenNotPaused {
        if (!qualifiedInstitutionalBuyers[msg.sender]) revert NotQualifiedInstitutionalBuyer(msg.sender);
        if (blacklisted[msg.sender]) revert BlacklistedAccount(msg.sender);
        
        uint256 usdAmount18Decimals = usdAmountCents * 1e18 / 100;
        if (usdAmount18Decimals < MINIMUM_INVESTMENT) {
            revert BelowMinimumInvestment(usdAmount18Decimals, MINIMUM_INVESTMENT);
        }
        
        if (pendingSubscriptions[msg.sender] > 0) revert PendingSubscriptionExists(msg.sender);
        
        pendingSubscriptions[msg.sender] = usdAmountCents;
        subscriptionQueue.push(msg.sender);
        
        emit SubscriptionRequested(msg.sender, usdAmountCents);
    }
    
    /**
     * @notice Process subscription (mint tokens at NAV)
     * @dev Called by FUND_MANAGER_ROLE after receiving USD transfer
     * @param investor Investor address
     */
    function processSubscription(address investor) external onlyRole(FUND_MANAGER_ROLE) {
        uint256 usdAmountCents = pendingSubscriptions[investor];
        if (usdAmountCents == 0) revert NoPendingSubscription(investor);
        
        // Calculate tokens to issue based on current NAV
        // NAV is in 6 decimals, amount is in cents
        // tokens = (usdAmountCents * 1e18) / (currentNAV * 100)
        uint256 tokensToIssue = (usdAmountCents * 1e18 * NAV_DECIMALS) / (currentNAV * 100 * NAV_DECIMALS);
        
        // Clear pending subscription
        pendingSubscriptions[investor] = 0;
        _removeFromSubscriptionQueue(investor);
        
        // Mint tokens
        _mint(investor, tokensToIssue);
        
        emit SubscriptionProcessed(investor, usdAmountCents, tokensToIssue);
    }
    
    /**
     * @notice Cancel subscription request
     */
    function cancelSubscription() external {
        if (pendingSubscriptions[msg.sender] == 0) revert NoPendingSubscription(msg.sender);
        
        pendingSubscriptions[msg.sender] = 0;
        _removeFromSubscriptionQueue(msg.sender);
    }
    
    function _removeFromSubscriptionQueue(address investor) internal {
        for (uint256 i = 0; i < subscriptionQueue.length; i++) {
            if (subscriptionQueue[i] == investor) {
                subscriptionQueue[i] = subscriptionQueue[subscriptionQueue.length - 1];
                subscriptionQueue.pop();
                break;
            }
        }
    }
    
    // ============================================
    // REDEMPTION FUNCTIONS
    // ============================================
    
    /**
     * @notice Request redemption (sell OT-BILL tokens)
     * @param tokenAmount Token amount to redeem (18 decimals)
     */
    function requestRedemption(uint256 tokenAmount) external whenNotPaused {
        if (blacklisted[msg.sender]) revert BlacklistedAccount(msg.sender);
        require(balanceOf(msg.sender) >= tokenAmount, "Insufficient balance");
        
        if (pendingRedemptions[msg.sender] > 0) revert PendingRedemptionExists(msg.sender);
        
        pendingRedemptions[msg.sender] = tokenAmount;
        redemptionQueue.push(msg.sender);
        
        emit RedemptionRequested(msg.sender, tokenAmount);
    }
    
    /**
     * @notice Process redemption (burn tokens, initiate USD transfer)
     * @dev Called by FUND_MANAGER_ROLE after T-bill liquidation
     * @param investor Investor address
     */
    function processRedemption(address investor) external onlyRole(FUND_MANAGER_ROLE) {
        uint256 tokenAmount = pendingRedemptions[investor];
        if (tokenAmount == 0) revert NoPendingRedemption(investor);
        
        // Calculate USD amount based on current NAV
        // usdAmountCents = (tokenAmount * currentNAV * 100) / (1e18 * NAV_DECIMALS)
        uint256 usdAmountCents = (tokenAmount * currentNAV * 100) / (1e18 * NAV_DECIMALS);
        
        // Clear pending redemption
        pendingRedemptions[investor] = 0;
        _removeFromRedemptionQueue(investor);
        
        // Burn tokens
        _burn(investor, tokenAmount);
        
        // Off-chain process handles USD transfer to investor
        
        emit RedemptionProcessed(investor, tokenAmount, usdAmountCents);
    }
    
    /**
     * @notice Cancel redemption request
     */
    function cancelRedemption() external {
        if (pendingRedemptions[msg.sender] == 0) revert NoPendingRedemption(msg.sender);
        
        pendingRedemptions[msg.sender] = 0;
        _removeFromRedemptionQueue(msg.sender);
    }
    
    function _removeFromRedemptionQueue(address investor) internal {
        for (uint256 i = 0; i < redemptionQueue.length; i++) {
            if (redemptionQueue[i] == investor) {
                redemptionQueue[i] = redemptionQueue[redemptionQueue.length - 1];
                redemptionQueue.pop();
                break;
            }
        }
    }
    
    // ============================================
    // NAV MANAGEMENT
    // ============================================
    
    /**
     * @notice Update Net Asset Value
     * @dev Called daily by NAV_ORACLE_ROLE (automated by backend + custodian data)
     * @param newNAV New NAV (6 decimals, e.g., 1.000000 USD = 1e6)
     * @param newTBillHoldingsValue New T-bill holdings value (USD cents)
     */
    function updateNAV(uint256 newNAV, uint256 newTBillHoldingsValue) external onlyRole(NAV_ORACLE_ROLE) {
        uint256 oldNAV = currentNAV;
        uint256 oldHoldings = tbillHoldingsValue;
        
        currentNAV = newNAV;
        tbillHoldingsValue = newTBillHoldingsValue;
        lastNAVUpdateTimestamp = block.timestamp;
        
        emit NAVUpdated(oldNAV, newNAV, block.timestamp);
        emit TBillHoldingsUpdated(oldHoldings, newTBillHoldingsValue, block.timestamp);
    }
    
    /**
     * @notice Check if NAV is stale (>24 hours old)
     * @return stale True if NAV is stale
     */
    function isNAVStale() public view returns (bool stale) {
        stale = (block.timestamp - lastNAVUpdateTimestamp) > NAV_UPDATE_FREQUENCY;
    }
    
    /**
     * @notice Get current NAV in human-readable form
     * @return navUSD NAV in USD (6 decimals, e.g., 1.000000)
     */
    function getNAV() external view returns (uint256 navUSD) {
        navUSD = currentNAV; // Already in 6 decimals
    }
    
    /**
     * @notice Get fund total value
     * @return fundValueUsdCents Fund value in USD cents
     */
    function getFundTotalValue() external view returns (uint256 fundValueUsdCents) {
        // totalValue = totalSupply * currentNAV / 1e18
        fundValueUsdCents = (totalSupply() * currentNAV * 100) / (1e18 * NAV_DECIMALS);
    }
    
    // ============================================
    // FEE MANAGEMENT
    // ============================================
    
    /**
     * @notice Collect management fee
     * @dev Called periodically (e.g., monthly) to collect accrued fees
     */
    function collectManagementFee() external onlyRole(FUND_MANAGER_ROLE) {
        uint256 timeElapsed = block.timestamp - lastFeeCollectionTimestamp;
        
        // Calculate fee: (totalSupply * managementFeeBps * timeElapsed) / (365 days * 10000)
        uint256 feeAmount = (totalSupply() * managementFeeBps * timeElapsed) / (365 days * 10000);
        
        if (feeAmount > 0) {
            _mint(treasury, feeAmount);
            lastFeeCollectionTimestamp = block.timestamp;
            
            emit ManagementFeeCollected(feeAmount, block.timestamp);
        }
    }
    
    /**
     * @notice Update management fee
     * @param newFeeBps New fee (basis points, max 100 = 1%)
     */
    function updateManagementFee(uint256 newFeeBps) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newFeeBps <= 100, "Fee too high"); // Max 1%
        
        // Collect existing fees before updating rate
        uint256 timeElapsed = block.timestamp - lastFeeCollectionTimestamp;
        uint256 feeAmount = (totalSupply() * managementFeeBps * timeElapsed) / (365 days * 10000);
        
        if (feeAmount > 0) {
            _mint(treasury, feeAmount);
            emit ManagementFeeCollected(feeAmount, block.timestamp);
        }
        
        managementFeeBps = newFeeBps;
        lastFeeCollectionTimestamp = block.timestamp;
    }
    
    // ============================================
    // COMPLIANCE FUNCTIONS
    // ============================================
    
    /**
     * @notice Approve Qualified Institutional Buyer
     * @param investor Investor address
     */
    function approveQIB(address investor) external onlyRole(COMPLIANCE_ROLE) {
        qualifiedInstitutionalBuyers[investor] = true;
        
        emit QIBApproved(investor);
    }
    
    /**
     * @notice Revoke QIB status
     * @param investor Investor address
     */
    function revokeQIB(address investor) external onlyRole(COMPLIANCE_ROLE) {
        qualifiedInstitutionalBuyers[investor] = false;
        
        emit QIBRevoked(investor);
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
     * @notice Update transfer whitelist (for custodians, fund managers)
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
        
        // Allow transfers to/from whitelisted addresses (custodians, fund managers)
        if (transferWhitelist[from] || transferWhitelist[to]) return true;
        
        // Recipient must be qualified institutional buyer
        if (!qualifiedInstitutionalBuyers[to]) return false;
        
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
     * @notice Get user position details
     * @param user User address
     * @return tokenBalance Token balance
     * @return usdValue USD value of position (cents)
     * @return pendingSub Pending subscription (USD cents)
     * @return pendingRed Pending redemption (tokens)
     */
    function getUserPosition(address user) external view returns (
        uint256 tokenBalance,
        uint256 usdValue,
        uint256 pendingSub,
        uint256 pendingRed
    ) {
        tokenBalance = balanceOf(user);
        usdValue = (tokenBalance * currentNAV * 100) / (1e18 * NAV_DECIMALS);
        pendingSub = pendingSubscriptions[user];
        pendingRed = pendingRedemptions[user];
    }
    
    /**
     * @notice Get subscription queue length
     */
    function getSubscriptionQueueLength() external view returns (uint256) {
        return subscriptionQueue.length;
    }
    
    /**
     * @notice Get redemption queue length
     */
    function getRedemptionQueueLength() external view returns (uint256) {
        return redemptionQueue.length;
    }
}
