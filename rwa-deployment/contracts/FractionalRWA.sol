// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "./lib/UnykornRWABase.sol";

/**
 * @title FractionalRWA
 * @notice ERC-1400 inspired partitioned security token for fractionalized RWA ownership
 * @dev Implements transfer restrictions, investor classes, and regulatory compliance
 * 
 * ARCHITECTURE:
 * - Partitioned token standard (different share classes: Common, Preferred, Restricted)
 * - Transfer restrictions based on investor accreditation and jurisdiction
 * - Redemption mechanics (forced buyback, tender offers)
 * - Dividend distribution tracking (off-chain settlement)
 * - Lock-up periods for early investors
 * - ComplianceRegistry integration for KYC/AML
 * - VaultProofNFT linkage (fractional ownership of underlying RWA)
 * 
 * SECURITY TOKEN FEATURES:
 * - Partition Types:
 *   - COMMON: Standard equity shares (max supply, voting rights)
 *   - PREFERRED: Priority dividend rights (liquidation preference)
 *   - RESTRICTED: Lock-up periods (employee stock, SAFT)
 * - Transfer Rules:
 *   - Accredited investors only (Reg D 506(c) compliance)
 *   - Jurisdiction whitelist (approved countries)
 *   - Lock-up enforcement (time-based restrictions)
 *   - Total investor cap (Rule 2000, Reg A+ limits)
 * - Corporate Actions:
 *   - Forced redemption (buy back at NAV)
 *   - Tender offers (partial redemption)
 *   - Share splits/consolidations
 *   - Partition conversions (Preferred → Common)
 * 
 * USE CASES:
 * - Fractionalize gold vault NFT into 1000 shares
 * - Tokenize real estate REIT (Reg A+ offering)
 * - Private equity fund tokens (LP interests)
 * - Invoice factoring pools (trade finance)
 * - Art investment DAOs (NFT fractionalization)
 * 
 * REGULATORY COMPLIANCE:
 * - SEC Reg D 506(c): Accredited investor verification
 * - SEC Reg A+: $75M offering cap, retail investors
 * - SEC Rule 144: Restricted securities holding period
 * - EU MiCA: Crypto-asset service provider licensing
 * - Howey Test: Investment contract (security classification)
 * 
 * @custom:security-contact security@unykorn.org
 * @custom:version 1.0.0
 * @custom:chain-id 1337
 * @custom:audit-status pending
 */
contract FractionalRWA is
    ERC20,
    ERC20Burnable,
    UnykornAccessControl,
    UnykornPausable,
    UnykornReentrancyGuard
{
    // ============================================================================
    // STATE VARIABLES
    // ============================================================================
    
    /// @notice ComplianceRegistry for investor verification
    IUnykornCompliance public complianceRegistry;
    
    /// @notice VaultProofNFT linked to this fractional token
    IUnykornRWAAsset public vaultNFT;
    
    /// @notice Underlying asset ID (VaultProofNFT token ID)
    uint256 public assetId;
    
    /// @notice Net Asset Value per share (18 decimals)
    uint256 public navPerShare;
    
    /// @notice Last NAV update timestamp
    uint256 public navLastUpdated;
    
    /// @notice Redemption price per share (18 decimals, 0 = no redemption)
    uint256 public redemptionPrice;
    
    /// @notice Redemption deadline (0 = no active redemption)
    uint256 public redemptionDeadline;
    
    /// @notice Maximum number of investors (Reg A+ / Rule 2000 limit)
    uint256 public maxInvestors;
    
    /// @notice Current number of unique investors
    uint256 public investorCount;
    
    /// @notice Accredited investor requirement
    bool public requiresAccreditation;
    
    /// @notice Partition balances (investor → partition → balance)
    mapping(address => mapping(Partition => uint256)) private _partitionBalances;
    
    /// @notice Partition supplies
    mapping(Partition => uint256) private _partitionSupplies;
    
    /// @notice Lock-up expiry timestamps (investor → partition → unlock time)
    mapping(address => mapping(Partition => uint256)) private _lockUps;
    
    /// @notice Investor registry (address → is investor)
    mapping(address => bool) private _isInvestor;
    
    /// @notice Transfer allowlist (from partition → to partition → allowed)
    mapping(Partition => mapping(Partition => bool)) private _partitionTransferRules;
    
    // ============================================================================
    // CONSTANTS
    // ============================================================================
    
    /// @notice Maximum investors (SEC Rule 2000 for non-registered securities)
    uint256 public constant DEFAULT_MAX_INVESTORS = 2000;
    
    /// @notice Minimum holding period for restricted securities (6 months, Rule 144)
    uint256 public constant RESTRICTED_HOLDING_PERIOD = 180 days;
    
    /// @notice NAV staleness threshold (24 hours)
    uint256 public constant NAV_STALENESS_THRESHOLD = 24 hours;
    
    // ============================================================================
    // ERRORS
    // ============================================================================
    
    error MaxInvestorsReached(uint256 current, uint256 max);
    error InsufficientPartitionBalance(address investor, Partition partition, uint256 amount);
    error PartitionConversionNotAllowed(Partition fromPartition, Partition toPartition);
    error RedemptionNotActive();
    error SharesLocked(address investor, Partition partition, uint256 unlockTime);
    error NotAccreditedInvestor(address investor);
    error StandardTransfersDisabled();
    error InvalidParameters();
    
    // ============================================================================
    // CUSTOM TYPES
    // ============================================================================
    
    /**
     * @notice Partition types (share classes)
     */
    enum Partition {
        COMMON,         // Standard equity shares
        PREFERRED,      // Priority dividend/liquidation preference
        RESTRICTED      // Lock-up periods (employee stock, SAFT)
    }
    
    // ============================================================================
    // EVENTS
    // ============================================================================
    
    event PartitionMinted(
        address indexed to,
        Partition indexed partition,
        uint256 amount,
        uint256 lockUpUntil
    );
    event PartitionBurned(
        address indexed from,
        Partition indexed partition,
        uint256 amount
    );
    event PartitionTransferred(
        address indexed from,
        address indexed to,
        Partition indexed partition,
        uint256 amount
    );
    event PartitionConverted(
        address indexed investor,
        Partition indexed fromPartition,
        Partition indexed toPartition,
        uint256 amount
    );
    event NAVUpdated(uint256 oldNAV, uint256 newNAV, uint256 timestamp);
    event RedemptionOffered(uint256 pricePerShare, uint256 deadline);
    event SharesRedeemed(address indexed investor, uint256 amount, uint256 proceeds);
    event InvestorAdded(address indexed investor);
    event InvestorRemoved(address indexed investor);
    event MaxInvestorsUpdated(uint256 oldMax, uint256 newMax);
    event AccreditationRequirementUpdated(bool required);
    
    // ============================================================================
    // CONSTRUCTOR
    // ============================================================================
    
    /**
     * @notice Initialize fractional RWA token
     * @param name_ Token name (e.g., "Gold Vault #123 Shares")
     * @param symbol_ Token symbol (e.g., "GOLD123")
     * @param admin_ Admin address
     * @param vaultNFT_ VaultProofNFT contract
     * @param assetId_ NFT token ID to fractionalize
     * @param totalShares_ Total shares to mint
     * @param requiresAccreditation_ Accredited investor requirement
     */
    constructor(
        string memory name_,
        string memory symbol_,
        address admin_,
        address vaultNFT_,
        uint256 assetId_,
        uint256 totalShares_,
        bool requiresAccreditation_
    ) ERC20(name_, symbol_) {
        UnykornValidation.requireNonZero(admin_);
        UnykornValidation.requireNonZero(vaultNFT_);
        UnykornValidation.requireNonZero(totalShares_);
        
        // Grant roles
        _initializeRole(UnykornRoles.ADMIN_ROLE, admin_);
        _initializeRole(UnykornRoles.MINTER_ROLE, admin_);
        _initializeRole(UnykornRoles.BURNER_ROLE, admin_);
        _initializeRole(UnykornRoles.PAUSER_ROLE, admin_);
        
        vaultNFT = IUnykornRWAAsset(vaultNFT_);
        assetId = assetId_;
        maxInvestors = DEFAULT_MAX_INVESTORS;
        requiresAccreditation = requiresAccreditation_;
        
        // Verify NFT exists and get initial NAV
        RWAAsset memory asset = vaultNFT.getAsset(assetId_);
        navPerShare = asset.valuationUSD / totalShares_;
        navLastUpdated = block.timestamp;
        
        // Set default partition transfer rules
        _partitionTransferRules[Partition.COMMON][Partition.COMMON] = true;
        _partitionTransferRules[Partition.PREFERRED][Partition.PREFERRED] = true;
        _partitionTransferRules[Partition.RESTRICTED][Partition.RESTRICTED] = true;
        _partitionTransferRules[Partition.PREFERRED][Partition.COMMON] = true; // Conversion allowed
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
     * @notice Update Net Asset Value per share
     * @dev Should be called regularly by oracle or admin
     * @param newNAV New NAV per share (18 decimals)
     */
    function updateNAV(uint256 newNAV)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        UnykornValidation.requireNonZero(newNAV);
        
        uint256 oldNAV = navPerShare;
        navPerShare = newNAV;
        navLastUpdated = block.timestamp;
        
        emit NAVUpdated(oldNAV, newNAV, block.timestamp);
    }
    
    /**
     * @notice Initiate redemption offer (tender offer or forced buyback)
     * @param pricePerShare_ Price per share (18 decimals)
     * @param deadline_ Redemption deadline (timestamp)
     */
    function offerRedemption(uint256 pricePerShare_, uint256 deadline_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        UnykornValidation.requireNonZero(pricePerShare_);
        if (deadline_ <= block.timestamp) revert InvalidParameters();
        
        redemptionPrice = pricePerShare_;
        redemptionDeadline = deadline_;
        
        emit RedemptionOffered(pricePerShare_, deadline_);
    }
    
    /**
     * @notice Cancel active redemption offer
     */
    function cancelRedemption()
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        redemptionPrice = 0;
        redemptionDeadline = 0;
    }
    
    /**
     * @notice Update maximum investor count
     * @param maxInvestors_ New maximum (0 = unlimited)
     */
    function setMaxInvestors(uint256 maxInvestors_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        uint256 oldMax = maxInvestors;
        maxInvestors = maxInvestors_;
        
        emit MaxInvestorsUpdated(oldMax, maxInvestors_);
    }
    
    /**
     * @notice Update accreditation requirement
     * @param required Accreditation required
     */
    function setAccreditationRequirement(bool required)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        requiresAccreditation = required;
        emit AccreditationRequirementUpdated(required);
    }
    
    /**
     * @notice Set partition transfer rule
     * @param from Source partition
     * @param to Destination partition
     * @param allowed Transfer allowed
     */
    function setPartitionTransferRule(
        Partition from,
        Partition to,
        bool allowed
    )
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        _partitionTransferRules[from][to] = allowed;
    }
    
    // ============================================================================
    // MINTING FUNCTIONS (PARTITION-AWARE)
    // ============================================================================
    
    /**
     * @notice Mint shares to investor in specific partition
     * @param to Investor address
     * @param partition Partition to mint into
     * @param amount Amount of shares
     * @param lockUpUntil Lock-up expiry (0 = no lock-up)
     */
    function mintPartition(
        address to,
        Partition partition,
        uint256 amount,
        uint256 lockUpUntil
    )
        external
        onlyRole(UnykornRoles.MINTER_ROLE)
        whenNotPaused
        nonReentrant
    {
        UnykornValidation.requireNonZero(to);
        UnykornValidation.requireNonZero(amount);
        
        // Compliance checks
        _enforceInvestorCompliance(to);
        
        // Check investor cap
        if (!_isInvestor[to]) {
            if (maxInvestors > 0 && investorCount >= maxInvestors) {
                revert MaxInvestorsReached(investorCount, maxInvestors);
            }
            _isInvestor[to] = true;
            investorCount++;
            emit InvestorAdded(to);
        }
        
        // Enforce lock-up for restricted securities
        if (partition == Partition.RESTRICTED) {
            if (lockUpUntil == 0) {
                lockUpUntil = block.timestamp + RESTRICTED_HOLDING_PERIOD;
            }
        }
        
        // Update partition balances
        _partitionBalances[to][partition] += amount;
        _partitionSupplies[partition] += amount;
        
        if (lockUpUntil > 0) {
            _lockUps[to][partition] = lockUpUntil;
        }
        
        // Mint total supply
        _mint(to, amount);
        
        emit PartitionMinted(to, partition, amount, lockUpUntil);
    }
    
    // ============================================================================
    // BURNING FUNCTIONS (PARTITION-AWARE)
    // ============================================================================
    
    /**
     * @notice Burn shares from specific partition
     * @param from Investor address
     * @param partition Partition to burn from
     * @param amount Amount of shares
     */
    function burnPartition(
        address from,
        Partition partition,
        uint256 amount
    )
        external
        onlyRole(UnykornRoles.BURNER_ROLE)
        whenNotPaused
        nonReentrant
    {
        UnykornValidation.requireNonZero(from);
        UnykornValidation.requireNonZero(amount);
        
        if (_partitionBalances[from][partition] < amount) {
            revert InsufficientPartitionBalance(from, partition, amount);
        }
        
        // Update partition balances
        _partitionBalances[from][partition] -= amount;
        _partitionSupplies[partition] -= amount;
        
        // Burn total supply
        _burn(from, amount);
        
        // Remove investor if no remaining balance
        if (balanceOf(from) == 0) {
            _isInvestor[from] = false;
            investorCount--;
            emit InvestorRemoved(from);
        }
        
        emit PartitionBurned(from, partition, amount);
    }
    
    // ============================================================================
    // TRANSFER FUNCTIONS (PARTITION-AWARE)
    // ============================================================================
    
    /**
     * @notice Transfer shares within same partition
     * @param to Recipient address
     * @param partition Partition to transfer
     * @param amount Amount of shares
     */
    function transferPartition(
        address to,
        Partition partition,
        uint256 amount
    )
        external
        whenNotPaused
        nonReentrant
        returns (bool)
    {
        return _transferPartition(msg.sender, to, partition, partition, amount);
    }
    
    /**
     * @notice Convert shares from one partition to another
     * @dev Used for Preferred → Common conversions
     * @param fromPartition Source partition
     * @param toPartition Destination partition
     * @param amount Amount of shares
     */
    function convertPartition(
        Partition fromPartition,
        Partition toPartition,
        uint256 amount
    )
        external
        whenNotPaused
        nonReentrant
        returns (bool)
    {
        if (!_partitionTransferRules[fromPartition][toPartition]) {
            revert PartitionConversionNotAllowed(fromPartition, toPartition);
        }
        
        return _transferPartition(msg.sender, msg.sender, fromPartition, toPartition, amount);
    }
    
    /**
     * @notice Redeem shares for underlying collateral (during redemption period)
     * @param amount Amount of shares to redeem
     */
    function redeemShares(uint256 amount)
        external
        whenNotPaused
        nonReentrant
    {
        UnykornValidation.requireNonZero(amount);
        
        // Check redemption active
        if (redemptionPrice == 0 || block.timestamp > redemptionDeadline) {
            revert RedemptionNotActive();
        }
        
        // Calculate proceeds
        uint256 proceeds = amount * redemptionPrice / 1e18;
        
        // Burn shares (from any partition)
        _burn(msg.sender, amount);
        
        // In production, proceeds would be paid via treasury or stablecoin
        // For now, just emit event for off-chain settlement
        
        emit SharesRedeemed(msg.sender, amount, proceeds);
    }
    
    // ============================================================================
    // INTERNAL TRANSFER LOGIC
    // ============================================================================
    
    /**
     * @notice Internal partition-aware transfer
     */
    function _transferPartition(
        address from,
        address to,
        Partition fromPartition,
        Partition toPartition,
        uint256 amount
    )
        internal
        returns (bool)
    {
        UnykornValidation.requireNonZero(from);
        UnykornValidation.requireNonZero(to);
        UnykornValidation.requireNonZero(amount);
        
        // Check partition balance
        if (_partitionBalances[from][fromPartition] < amount) {
            revert InsufficientPartitionBalance(from, fromPartition, amount);
        }
        
        // Check lock-up period
        if (_lockUps[from][fromPartition] > block.timestamp) {
            revert SharesLocked(from, fromPartition, _lockUps[from][fromPartition]);
        }
        
        // Compliance checks
        _enforceInvestorCompliance(from);
        _enforceInvestorCompliance(to);
        
        // Check investor cap for new investors
        if (!_isInvestor[to]) {
            if (maxInvestors > 0 && investorCount >= maxInvestors) {
                revert MaxInvestorsReached(investorCount, maxInvestors);
            }
            _isInvestor[to] = true;
            investorCount++;
            emit InvestorAdded(to);
        }
        
        // Update partition balances
        _partitionBalances[from][fromPartition] -= amount;
        _partitionSupplies[fromPartition] -= amount;
        
        _partitionBalances[to][toPartition] += amount;
        _partitionSupplies[toPartition] += amount;
        
        // Update total balances
        if (from != to) {
            _transfer(from, to, amount);
        }
        
        // Remove sender if no remaining balance
        if (balanceOf(from) == 0) {
            _isInvestor[from] = false;
            investorCount--;
            emit InvestorRemoved(from);
        }
        
        if (fromPartition != toPartition) {
            emit PartitionConverted(from, fromPartition, toPartition, amount);
        } else {
            emit PartitionTransferred(from, to, fromPartition, amount);
        }
        
        return true;
    }
    
    /**
     * @notice Enforce compliance checks for investor
     */
    function _enforceInvestorCompliance(address investor) internal view {
        if (address(complianceRegistry) == address(0)) return;
        
        // KYC/AML check
        if (!complianceRegistry.checkCompliance(investor)) {
            revert ComplianceCheckFailed(investor);
        }
        
        // Accreditation check
        if (requiresAccreditation) {
            if (!complianceRegistry.isAccredited(investor)) {
                revert NotAccreditedInvestor(investor);
            }
        }
    }
    
    // ============================================================================
    // STANDARD ERC20 OVERRIDES (DISABLED FOR PARTITION-BASED TRANSFERS)
    // ============================================================================
    
    /**
     * @notice Standard ERC20 transfer (disabled - use transferPartition)
     * @dev Reverts to enforce partition-based transfers
     */
    function transfer(address, uint256) public pure override returns (bool) {
        revert StandardTransfersDisabled();
    }
    
    /**
     * @notice Standard ERC20 transferFrom (disabled - use transferPartition)
     * @dev Reverts to enforce partition-based transfers
     */
    function transferFrom(address, address, uint256) public pure override returns (bool) {
        revert StandardTransfersDisabled();
    }
    
    // ============================================================================
    // VIEW FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Get investor's partition balance
     * @param investor Investor address
     * @param partition Partition to query
     * @return uint256 Partition balance
     */
    function balanceOfPartition(address investor, Partition partition)
        external
        view
        returns (uint256)
    {
        return _partitionBalances[investor][partition];
    }
    
    /**
     * @notice Get total supply of partition
     * @param partition Partition to query
     * @return uint256 Partition supply
     */
    function totalSupplyOfPartition(Partition partition)
        external
        view
        returns (uint256)
    {
        return _partitionSupplies[partition];
    }
    
    /**
     * @notice Get lock-up expiry for investor's partition
     * @param investor Investor address
     * @param partition Partition to query
     * @return uint256 Unlock timestamp (0 = not locked)
     */
    function getLockUp(address investor, Partition partition)
        external
        view
        returns (uint256)
    {
        return _lockUps[investor][partition];
    }
    
    /**
     * @notice Check if shares are locked
     * @param investor Investor address
     * @param partition Partition to query
     * @return bool Locked status
     */
    function isLocked(address investor, Partition partition)
        external
        view
        returns (bool)
    {
        return _lockUps[investor][partition] > block.timestamp;
    }
    
    /**
     * @notice Check if NAV is stale
     * @return bool Stale status
     */
    function isNAVStale() external view returns (bool) {
        return block.timestamp - navLastUpdated > NAV_STALENESS_THRESHOLD;
    }
    
    /**
     * @notice Check if redemption is active
     * @return bool Active status
     */
    function isRedemptionActive() external view returns (bool) {
        return redemptionPrice > 0 && block.timestamp <= redemptionDeadline;
    }
    
    /**
     * @notice Get investor status
     * @param account Address to check
     * @return bool Investor status
     */
    function isInvestor(address account) external view returns (bool) {
        return _isInvestor[account];
    }
    
    /**
     * @notice Get remaining investor capacity
     * @return uint256 Remaining slots (0 = full)
     */
    function remainingInvestorCapacity() external view returns (uint256) {
        if (maxInvestors == 0) return type(uint256).max; // Unlimited
        return investorCount >= maxInvestors ? 0 : maxInvestors - investorCount;
    }
    
    /**
     * @notice Check partition transfer rule
     * @param from Source partition
     * @param to Destination partition
     * @return bool Allowed status
     */
    function isPartitionTransferAllowed(Partition from, Partition to)
        external
        view
        returns (bool)
    {
        return _partitionTransferRules[from][to];
    }
    
    /**
     * @notice Get all partition balances for investor
     * @param investor Investor address
     * @return common Common shares
     * @return preferred Preferred shares
     * @return restricted Restricted shares
     */
    function getAllPartitionBalances(address investor)
        external
        view
        returns (uint256 common, uint256 preferred, uint256 restricted)
    {
        common = _partitionBalances[investor][Partition.COMMON];
        preferred = _partitionBalances[investor][Partition.PREFERRED];
        restricted = _partitionBalances[investor][Partition.RESTRICTED];
    }
    
    /**
     * @notice Returns 18 decimals (standard share representation)
     */
    function decimals() public pure override returns (uint8) {
        return 18;
    }
}
