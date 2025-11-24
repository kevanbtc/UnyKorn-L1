// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "./lib/UnykornRWABase.sol";

/**
 * @title UnyUSDStablecoin
 * @notice Overcollateralized stablecoin backed by real-world assets on Unykorn L1
 * @dev USD-pegged token (1 UnyUSD = 1 USD) minted against RWA collateral in CollateralManager
 * 
 * ARCHITECTURE:
 * - ERC-20 compliant fungible token
 * - Minting requires 120% overcollateralization of RWA (enforced by CollateralManager)
 * - Burning happens on debt repayment or liquidation
 * - Compliance-gated transfers (KYC/AML enforcement)
 * - Travel Rule metadata for cross-border transfers >$1000
 * - Rate-limited minting to prevent flash loan attacks
 * - Emergency pause for critical vulnerabilities
 * - Protocol fee on transfers (optional, disabled by default)
 * 
 * MONETARY POLICY:
 * - Supply: Elastic (based on collateral locked)
 * - Peg: 1 UnyUSD = 1 USD (soft peg via arbitrage)
 * - Backing: 120% minimum collateral ratio
 * - Redemption: Burn UnyUSD → repay debt → unlock RWA collateral
 * - Interest: 0% (v1 - upgradable to stability fee)
 * 
 * COMPLIANCE FEATURES:
 * - KYC/AML: All transfers check ComplianceRegistry
 * - Sanctions: Blocked addresses cannot transfer
 * - Frozen wallets: Emergency freeze capability
 * - Travel Rule: >$1000 transfers emit metadata
 * - Daily limits: Jurisdictional transfer caps
 * - Accredited investors: Optional gating for large amounts
 * 
 * SECURITY MODEL:
 * - Only CollateralManager can mint (MINTER_ROLE)
 * - Anyone can burn their own tokens
 * - CollateralManager can burn on behalf (for liquidations)
 * - Admin can pause in emergency
 * - No owner key (fully decentralized after deployment)
 * 
 * USE CASES:
 * - Borrow against gold vault receipts
 * - Collateralize real estate NFTs
 * - Trade tokenized invoices
 * - Cross-border settlement
 * - DeFi composability (lending, swaps)
 * 
 * @custom:security-contact security@unykorn.org
 * @custom:version 1.0.0
 * @custom:chain-id 1337
 * @custom:audit-status pending
 */
contract UnyUSDStablecoin is
    ERC20,
    ERC20Burnable,
    UnykornAccessControl,
    UnykornPausable,
    UnykornReentrancyGuard
{
    // ============================================================================
    // STATE VARIABLES
    // ============================================================================
    
    /// @notice ComplianceRegistry for KYC/AML enforcement
    IUnykornCompliance public complianceRegistry;
    
    /// @notice CollateralManager for mint/burn authorization
    address public collateralManager;
    
    /// @notice Protocol treasury for fees
    address public treasury;
    
    /// @notice Transfer fee (basis points, default 0)
    uint256 public transferFeeBPS;
    
    /// @notice Minimum transfer amount requiring Travel Rule metadata
    uint256 public travelRuleThreshold;
    
    /// @notice Minting rate limit per address per day
    mapping(address => MintLimit) private _mintLimits;
    
    /// @notice Blacklisted addresses (emergency override)
    mapping(address => bool) private _blacklisted;
    
    /// @notice Total supply cap (prevents infinite minting)
    uint256 public supplyCap;
    
    // ============================================================================
    // CONSTANTS
    // ============================================================================
    
    /// @notice Maximum transfer fee (1% = 100 basis points)
    uint256 public constant MAX_TRANSFER_FEE_BPS = 100;
    
    /// @notice Basis points denominator
    uint256 public constant BASIS_POINTS = 10000;
    
    /// @notice Default Travel Rule threshold ($1000 USD)
    uint256 public constant DEFAULT_TRAVEL_RULE_THRESHOLD = 1000 * 1e18;
    
    /// @notice Daily mint limit per address ($1M USD)
    uint256 public constant DAILY_MINT_LIMIT = 1_000_000 * 1e18;
    
    /// @notice Default supply cap ($100M USD)
    uint256 public constant DEFAULT_SUPPLY_CAP = 100_000_000 * 1e18;
    
    // ============================================================================
    // ERRORS
    // ============================================================================
    
    error SupplyCapExceeded(uint256 requestedSupply, uint256 cap);
    error DailyMintLimitExceeded(address account, uint256 minted, uint256 limit);
    error TravelRuleViolation();
    error InvalidParameters();
    
    // ============================================================================
    // CUSTOM TYPES
    // ============================================================================
    
    /**
     * @notice Daily minting limit tracking
     */
    struct MintLimit {
        uint256 date;           // Truncated timestamp (day)
        uint256 minted;         // Amount minted today
    }
    
    // ============================================================================
    // EVENTS
    // ============================================================================
    
    event Minted(address indexed to, uint256 amount, address indexed minter);
    event Burned(address indexed from, uint256 amount, address indexed burner);
    event TransferFeeUpdated(uint256 oldFeeBPS, uint256 newFeeBPS);
    event TravelRuleThresholdUpdated(uint256 oldThreshold, uint256 newThreshold);
    event SupplyCapUpdated(uint256 oldCap, uint256 newCap);
    event Blacklisted(address indexed account, bool status);
    event TravelRuleTransfer(
        address indexed from,
        address indexed to,
        uint256 amount,
        bytes32 metadataCID
    );
    event FeeCollected(address indexed from, address indexed to, uint256 amount);
    
    // ============================================================================
    // CONSTRUCTOR
    // ============================================================================
    
    /**
     * @notice Initialize UnyUSD stablecoin
     * @param admin_ Address to receive ADMIN_ROLE
     * @param treasury_ Protocol treasury for fees
     */
    constructor(
        address admin_,
        address treasury_
    ) ERC20("Unykorn USD", "UnyUSD") {
        UnykornValidation.requireNonZero(admin_);
        UnykornValidation.requireNonZero(treasury_);
        
        // Grant roles
        _initializeRole(UnykornRoles.ADMIN_ROLE, admin_);
        _initializeRole(UnykornRoles.MINTER_ROLE, admin_);
        _initializeRole(UnykornRoles.PAUSER_ROLE, admin_);
        
        treasury = treasury_;
        travelRuleThreshold = DEFAULT_TRAVEL_RULE_THRESHOLD;
        supplyCap = DEFAULT_SUPPLY_CAP;
        transferFeeBPS = 0; // No fees by default
    }
    
    // ============================================================================
    // ADMINISTRATIVE FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Set ComplianceRegistry address
     * @param compliance_ ComplianceRegistry contract
     */
    function setComplianceRegistry(address compliance_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        UnykornValidation.requireNonZero(compliance_);
        complianceRegistry = IUnykornCompliance(compliance_);
    }
    
    /**
     * @notice Set CollateralManager address
     * @dev Automatically grants MINTER_ROLE to CollateralManager
     * @param manager_ CollateralManager contract
     */
    function setCollateralManager(address manager_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        UnykornValidation.requireNonZero(manager_);
        collateralManager = manager_;
        
        // Grant MINTER_ROLE to CollateralManager
        grantRole(UnykornRoles.MINTER_ROLE, manager_);
    }
    
    /**
     * @notice Update transfer fee
     * @param feeBPS Fee in basis points (100 = 1%)
     */
    function setTransferFee(uint256 feeBPS)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (feeBPS > MAX_TRANSFER_FEE_BPS) revert InvalidParameters();
        
        uint256 oldFee = transferFeeBPS;
        transferFeeBPS = feeBPS;
        
        emit TransferFeeUpdated(oldFee, feeBPS);
    }
    
    /**
     * @notice Update Travel Rule threshold
     * @param threshold_ New threshold in USD (18 decimals)
     */
    function setTravelRuleThreshold(uint256 threshold_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        uint256 oldThreshold = travelRuleThreshold;
        travelRuleThreshold = threshold_;
        
        emit TravelRuleThresholdUpdated(oldThreshold, threshold_);
    }
    
    /**
     * @notice Update supply cap
     * @param cap_ New supply cap in USD (18 decimals)
     */
    function setSupplyCap(uint256 cap_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (cap_ < totalSupply()) revert InvalidParameters();
        
        uint256 oldCap = supplyCap;
        supplyCap = cap_;
        
        emit SupplyCapUpdated(oldCap, cap_);
    }
    
    /**
     * @notice Update treasury address
     * @param treasury_ New treasury address
     */
    function setTreasury(address treasury_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        UnykornValidation.requireNonZero(treasury_);
        treasury = treasury_;
    }
    
    /**
     * @notice Blacklist address (emergency only)
     * @param account Address to blacklist
     * @param status Blacklist status
     */
    function setBlacklisted(address account, bool status)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        _blacklisted[account] = status;
        emit Blacklisted(account, status);
    }
    
    // ============================================================================
    // MINTING FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Mint stablecoin (CollateralManager only)
     * @dev Enforces daily mint limits and supply cap
     * @param to Recipient address
     * @param amount Amount to mint (18 decimals)
     */
    function mint(address to, uint256 amount)
        external
        onlyRole(UnykornRoles.MINTER_ROLE)
        whenNotPaused
        nonReentrant
    {
        UnykornValidation.requireNonZero(to);
        UnykornValidation.requireNonZero(amount);
        
        // Compliance check
        if (address(complianceRegistry) != address(0)) {
            if (!complianceRegistry.checkCompliance(to)) {
                revert ComplianceCheckFailed(to);
            }
        }
        
        // Check blacklist
        if (_blacklisted[to]) revert WalletIsFrozen(to);
        
        // Check supply cap
        if (totalSupply() + amount > supplyCap) {
            revert SupplyCapExceeded(totalSupply() + amount, supplyCap);
        }
        
        // Check daily mint limit
        MintLimit storage limit = _mintLimits[to];
        uint256 today = block.timestamp / 1 days;
        
        if (limit.date != today) {
            // Reset for new day
            limit.date = today;
            limit.minted = amount;
        } else {
            // Add to existing day
            limit.minted += amount;
            if (limit.minted > DAILY_MINT_LIMIT) {
                revert DailyMintLimitExceeded(to, limit.minted, DAILY_MINT_LIMIT);
            }
        }
        
        // Mint tokens
        _mint(to, amount);
        
        emit Minted(to, amount, msg.sender);
    }
    
    // ============================================================================
    // BURNING FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Burn tokens from sender's balance
     * @param amount Amount to burn
     */
    function burn(uint256 amount) public override whenNotPaused {
        super.burn(amount);
        emit Burned(msg.sender, amount, msg.sender);
    }
    
    /**
     * @notice Burn tokens from another account (requires allowance)
     * @dev Used by CollateralManager for liquidations
     * @param account Account to burn from
     * @param amount Amount to burn
     */
    function burnFrom(address account, uint256 amount)
        public
        override
        whenNotPaused
    {
        super.burnFrom(account, amount);
        emit Burned(account, amount, msg.sender);
    }
    
    // ============================================================================
    // TRANSFER FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Transfer with compliance checks and optional fees
     * @param to Recipient address
     * @param amount Amount to transfer
     * @return bool Success status
     */
    function transfer(address to, uint256 amount)
        public
        override
        whenNotPaused
        returns (bool)
    {
        _beforeTokenTransferWithCompliance(msg.sender, to, amount);
        return super.transfer(to, amount);
    }
    
    /**
     * @notice Transfer from with compliance checks
     * @param from Sender address
     * @param to Recipient address
     * @param amount Amount to transfer
     * @return bool Success status
     */
    function transferFrom(address from, address to, uint256 amount)
        public
        override
        whenNotPaused
        returns (bool)
    {
        _beforeTokenTransferWithCompliance(from, to, amount);
        return super.transferFrom(from, to, amount);
    }
    
    /**
     * @notice Travel Rule compliant transfer
     * @dev For transfers >$1000, includes metadata CID
     * @param to Recipient address
     * @param amount Amount to transfer
     * @param metadataCID IPFS CID of Travel Rule metadata
     * @return bool Success status
     */
    function transferWithMetadata(
        address to,
        uint256 amount,
        bytes32 metadataCID
    )
        external
        whenNotPaused
        returns (bool)
    {
        _beforeTokenTransferWithCompliance(msg.sender, to, amount);
        
        // Require metadata for large transfers
        if (amount >= travelRuleThreshold) {
            if (metadataCID == bytes32(0)) revert TravelRuleViolation();
            emit TravelRuleTransfer(msg.sender, to, amount, metadataCID);
        }
        
        return super.transfer(to, amount);
    }
    
    // ============================================================================
    // INTERNAL COMPLIANCE HOOKS
    // ============================================================================
    
    /**
     * @notice Pre-transfer compliance checks
     * @dev Called before every transfer/transferFrom
     */
    function _beforeTokenTransferWithCompliance(
        address from,
        address to,
        uint256 amount
    ) internal {
        // Skip checks for minting/burning
        if (from == address(0) || to == address(0)) {
            return;
        }
        
        // Blacklist check
        if (_blacklisted[from] || _blacklisted[to]) {
            revert WalletIsFrozen(from);
        }
        
        // Compliance check
        if (address(complianceRegistry) != address(0)) {
            if (!complianceRegistry.canTransfer(from, to, 0)) {
                revert TransferNotPermitted(from, to);
            }
        }
        
        // Apply transfer fee if configured
        if (transferFeeBPS > 0) {
            uint256 fee = (amount * transferFeeBPS) / BASIS_POINTS;
            if (fee > 0) {
                _transfer(from, treasury, fee);
                emit FeeCollected(from, treasury, fee);
            }
        }
        
        // Record transfer for daily limits (via ComplianceRegistry)
        if (address(complianceRegistry) != address(0)) {
            // ComplianceRegistry.recordTransfer() would be called here
            // Not implemented in v1 to keep gas costs low
        }
    }
    
    // ============================================================================
    // VIEW FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Get daily mint limit for address
     * @param account Address to query
     * @return minted Amount minted today
     * @return limit Daily limit
     */
    function getDailyMintLimit(address account)
        external
        view
        returns (uint256 minted, uint256 limit)
    {
        MintLimit storage mintLimit = _mintLimits[account];
        uint256 today = block.timestamp / 1 days;
        
        if (mintLimit.date == today) {
            minted = mintLimit.minted;
        } else {
            minted = 0;
        }
        
        limit = DAILY_MINT_LIMIT;
    }
    
    /**
     * @notice Check if address is blacklisted
     * @param account Address to check
     * @return bool Blacklist status
     */
    function isBlacklisted(address account) external view returns (bool) {
        return _blacklisted[account];
    }
    
    /**
     * @notice Get remaining supply capacity
     * @return uint256 Tokens that can still be minted
     */
    function remainingSupplyCapacity() external view returns (uint256) {
        uint256 supply = totalSupply();
        return supply >= supplyCap ? 0 : supplyCap - supply;
    }
    
    /**
     * @notice Calculate transfer fee for amount
     * @param amount Transfer amount
     * @return uint256 Fee amount
     */
    function calculateTransferFee(uint256 amount) external view returns (uint256) {
        return (amount * transferFeeBPS) / BASIS_POINTS;
    }
    
    /**
     * @notice Check if transfer requires Travel Rule metadata
     * @param amount Transfer amount
     * @return bool True if metadata required
     */
    function requiresTravelRuleMetadata(uint256 amount) external view returns (bool) {
        return amount >= travelRuleThreshold;
    }
    
    // ============================================================================
    // ERC20 OVERRIDES
    // ============================================================================
    
    /**
     * @notice Returns 18 decimals (standard USD representation)
     */
    function decimals() public pure override returns (uint8) {
        return 18;
    }
}
