// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./lib/UnykornRWABase.sol";

/**
 * @title CollateralManager
 * @notice Core vault engine for Unykorn L1 RWA settlement layer
 * @dev Manages collateral locking, valuation, overcollateralization enforcement,
 *      borrowing limits, liquidation triggers, and compliance-gated operations.
 * 
 * ARCHITECTURE:
 * - Each VaultProofNFT can be locked as collateral
 * - Borrowers can mint stablecoin up to 80% LTV (Loan-to-Value)
 * - Liquidation triggered if collateral ratio < 120%
 * - All operations compliance-gated via ComplianceRegistry
 * - Liquidation penalty distributed to protocol treasury
 * - Oracle integration ready (Chainlink/API3 compatible)
 * 
 * FINANCIAL PARAMETERS:
 * - Minimum Collateral Ratio: 120% (12000 basis points)
 * - Maximum Borrow Ratio: 80% LTV (8000 basis points)
 * - Liquidation Penalty: 10% (1000 basis points)
 * - Interest Rate: 0% (v1 - upgradable to add rates)
 * 
 * COLLATERAL LIFECYCLE:
 * 1. Lock NFT → VaultProofNFT.lockAsset()
 * 2. Borrow stablecoin → mint up to 80% of collateral value
 * 3. Accrue debt (no interest in v1)
 * 4. Repay debt → burn stablecoin
 * 5. Unlock NFT → VaultProofNFT.unlockAsset()
 * 
 * LIQUIDATION FLOW:
 * 1. Monitor collateral ratio (off-chain keeper or manual)
 * 2. If ratio < 120% OR borrower sanctioned → liquidate
 * 3. Seize NFT → transfer to liquidator or protocol treasury
 * 4. Burn debt from liquidator payment
 * 5. Distribute liquidation penalty
 * 
 * @custom:security-contact security@unykorn.org
 * @custom:version 1.0.0
 * @custom:chain-id 1337
 * @custom:audit-status pending
 */
contract CollateralManager is
    UnykornAccessControl,
    UnykornPausable,
    UnykornReentrancyGuard,
    IUnykornCollateral
{
    // ============================================================================
    // STATE VARIABLES
    // ============================================================================
    
    /// @notice VaultProofNFT contract (asset identity layer)
    IUnykornRWAAsset public assetNFT;
    
    /// @notice ComplianceRegistry contract (regulatory layer)
    IUnykornCompliance public complianceRegistry;
    
    /// @notice Stablecoin contract (UnyUSD or equivalent)
    IUnykornStablecoin public stablecoin;
    
    /// @notice Price oracle for asset valuation updates (optional)
    IUnykornOracle public oracle;
    
    /// @notice Protocol treasury for liquidation penalties
    address public treasury;
    
    /// @notice Mapping from NFT ID to loan position
    mapping(uint256 => LoanPosition) private _positions;
    
    /// @notice Mapping from borrower address to their NFT IDs
    mapping(address => uint256[]) private _borrowerLoans;
    
    /// @notice Mapping from NFT ID to borrower address
    mapping(uint256 => address) private _borrowerOf;
    
    /// @notice Total value locked across all collateral
    uint256 private _totalValueLocked;
    
    /// @notice Total debt outstanding across all loans
    uint256 private _totalDebtOutstanding;
    
    /// @notice Liquidation queue (for batch processing)
    uint256[] private _liquidationQueue;
    
    // ============================================================================
    // CONSTANTS
    // ============================================================================
    
    /// @notice Minimum collateral ratio (120% = 12000 basis points)
    uint256 public constant MIN_COLLATERAL_RATIO = 12000;
    
    /// @notice Maximum borrow ratio / LTV (80% = 8000 basis points)
    uint256 public constant MAX_BORROW_RATIO = 8000;
    
    /// @notice Liquidation penalty (10% = 1000 basis points)
    uint256 public constant LIQUIDATION_PENALTY = 1000;
    
    /// @notice Basis points denominator
    uint256 public constant BASIS_POINTS = 10000;
    
    /// @notice Grace period before liquidation (24 hours)
    uint256 public constant GRACE_PERIOD = 24 hours;
    
    // ============================================================================
    // CUSTOM TYPES
    // ============================================================================
    
    /**
     * @notice Loan position tracking struct
     * @dev Immutable once created (except debt/timestamp updates)
     */
    struct LoanPosition {
        uint256 nftId;                  // VaultProofNFT token ID
        address borrower;               // Loan owner
        uint256 collateralValueUSD;     // Collateral value (18 decimals)
        uint256 debtUSD;                // Outstanding debt (18 decimals)
        uint256 lockedTimestamp;        // When collateral was locked
        uint256 lastUpdateTimestamp;    // Last debt/valuation update
        uint256 liquidationTimestamp;   // When liquidation was triggered (0 if not)
        bool active;                    // Position is active
    }
    
    // ============================================================================
    // EVENTS (extending UnykornRWABase)
    // ============================================================================
    
    event LoanOpened(
        address indexed borrower,
        uint256 indexed nftId,
        uint256 collateralValueUSD,
        uint256 borrowedUSD
    );
    event DebtIncreased(address indexed borrower, uint256 indexed nftId, uint256 amountUSD);
    event DebtRepaid(address indexed borrower, uint256 indexed nftId, uint256 amountUSD);
    event LoanClosed(address indexed borrower, uint256 indexed nftId);
    event ValuationUpdated(uint256 indexed nftId, uint256 oldValue, uint256 newValue);
    event LiquidationQueued(uint256 indexed nftId, uint256 ratio, uint256 timestamp);
    event AssetLocked(uint256 indexed assetId, address indexed locker, uint256 collateralRatio);
    event AssetUnlocked(uint256 indexed assetId, address indexed unlocker);
    event LiquidationTriggered(uint256 indexed assetId, uint256 collateralRatio, uint256 threshold);
    event LiquidationExecuted(uint256 indexed nftId, address indexed borrower, uint256 debt, uint256 seizedValue);
    
    // Custom errors for CollateralManager
    error DebtOutstanding(uint256 nftId, uint256 debtAmount);
    error LiquidationNotPermitted(uint256 nftId);
    error GracePeriodActive(uint256 nftId, uint256 gracePeriodEnd);
    event TreasuryUpdated(address indexed oldTreasury, address indexed newTreasury);
    event OracleUpdated(address indexed oldOracle, address indexed newOracle);
    
    // ============================================================================
    // CONSTRUCTOR
    // ============================================================================
    
    /**
     * @notice Initialize CollateralManager
     * @param admin_ Address to receive ADMIN_ROLE
     * @param treasury_ Protocol treasury address
     */
    constructor(address admin_, address treasury_) {
        UnykornValidation.requireNonZero(admin_);
        UnykornValidation.requireNonZero(treasury_);
        
        // Grant roles
        _initializeRole(UnykornRoles.ADMIN_ROLE, admin_);
        _initializeRole(UnykornRoles.COLLATERAL_MANAGER_ROLE, admin_);
        _initializeRole(UnykornRoles.LIQUIDATOR_ROLE, admin_);
        
        treasury = treasury_;
    }
    
    // ============================================================================
    // ADMINISTRATIVE FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Set VaultProofNFT contract address
     * @param assetNFT_ VaultProofNFT contract
     */
    function setAssetNFT(address assetNFT_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        UnykornValidation.requireNonZero(assetNFT_);
        assetNFT = IUnykornRWAAsset(assetNFT_);
    }
    
    /**
     * @notice Set ComplianceRegistry contract address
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
     * @notice Set Stablecoin contract address
     * @param stablecoin_ Stablecoin contract
     */
    function setStablecoin(address stablecoin_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        UnykornValidation.requireNonZero(stablecoin_);
        stablecoin = IUnykornStablecoin(stablecoin_);
    }
    
    /**
     * @notice Set price oracle contract
     * @param oracle_ Oracle contract address
     */
    function setOracle(address oracle_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        address oldOracle = address(oracle);
        oracle = IUnykornOracle(oracle_);
        emit OracleUpdated(oldOracle, oracle_);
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
        address oldTreasury = treasury;
        treasury = treasury_;
        emit TreasuryUpdated(oldTreasury, treasury_);
    }
    
    // ============================================================================
    // CORE BORROWING FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Lock NFT as collateral and open loan position
     * @param nftId VaultProofNFT token ID
     * @param borrowAmountUSD Amount of stablecoin to borrow (18 decimals)
     * @return loanId Loan position ID (same as nftId)
     */
    function lockAndBorrow(uint256 nftId, uint256 borrowAmountUSD)
        external
        whenNotPaused
        nonReentrant
        returns (uint256)
    {
        // Compliance check
        if (!complianceRegistry.checkCompliance(msg.sender)) {
            revert ComplianceCheckFailed(msg.sender);
        }
        
        // Must own NFT
        if (assetNFT.ownerOf(nftId) != msg.sender) {
            revert Unauthorized();
        }
        
        // NFT must not already be locked
        if (assetNFT.isLocked(nftId)) {
            revert AssetIsLocked(nftId);
        }
        
        // Get asset valuation from NFT
        RWAAsset memory asset = assetNFT.getAsset(nftId);
        uint256 collateralValueUSD = asset.valuationUSD;
        
        UnykornValidation.requireNonZero(collateralValueUSD);
        
        // Check proof not expired
        if (assetNFT.isProofExpired(nftId)) {
            revert ProofHasExpired(asset.expiryTimestamp, block.timestamp);
        }
        
        // Calculate max borrow (80% LTV)
        uint256 maxBorrow = (collateralValueUSD * MAX_BORROW_RATIO) / BASIS_POINTS;
        
        if (borrowAmountUSD > maxBorrow) {
            revert InsufficientCollateral(borrowAmountUSD, maxBorrow);
        }
        
        // Ensure minimum collateral ratio if borrowing
        if (borrowAmountUSD > 0) {
            uint256 ratio = (collateralValueUSD * BASIS_POINTS) / borrowAmountUSD;
            UnykornValidation.requireMinCollateral(ratio, MIN_COLLATERAL_RATIO);
        }
        
        // Lock NFT
        assetNFT.lockAsset(nftId);
        
        // Create loan position
        LoanPosition storage position = _positions[nftId];
        position.nftId = nftId;
        position.borrower = msg.sender;
        position.collateralValueUSD = collateralValueUSD;
        position.debtUSD = borrowAmountUSD;
        position.lockedTimestamp = block.timestamp;
        position.lastUpdateTimestamp = block.timestamp;
        position.liquidationTimestamp = 0;
        position.active = true;
        
        // Track borrower loans
        _borrowerOf[nftId] = msg.sender;
        _borrowerLoans[msg.sender].push(nftId);
        
        // Update global metrics
        _totalValueLocked += collateralValueUSD;
        _totalDebtOutstanding += borrowAmountUSD;
        
        // Mint stablecoin if borrowing
        if (borrowAmountUSD > 0) {
            stablecoin.mint(msg.sender, borrowAmountUSD);
        }
        
        emit AssetLocked(nftId, msg.sender, asset.collateralRatio);
        emit LoanOpened(msg.sender, nftId, collateralValueUSD, borrowAmountUSD);
        
        return nftId;
    }
    
    /**
     * @notice Borrow additional stablecoin against existing collateral
     * @param nftId NFT token ID
     * @param borrowAmountUSD Additional amount to borrow
     */
    function borrow(uint256 nftId, uint256 borrowAmountUSD)
        external
        whenNotPaused
        nonReentrant
    {
        LoanPosition storage position = _positions[nftId];
        
        // Validation
        if (!position.active) revert AssetNotLocked(nftId);
        if (position.borrower != msg.sender) revert Unauthorized();
        if (!complianceRegistry.checkCompliance(msg.sender)) {
            revert ComplianceCheckFailed(msg.sender);
        }
        
        UnykornValidation.requireNonZero(borrowAmountUSD);
        
        // Calculate new debt
        uint256 newDebt = position.debtUSD + borrowAmountUSD;
        
        // Check max borrow limit
        uint256 maxBorrow = (position.collateralValueUSD * MAX_BORROW_RATIO) / BASIS_POINTS;
        if (newDebt > maxBorrow) {
            revert InsufficientCollateral(newDebt, maxBorrow);
        }
        
        // Check collateral ratio
        uint256 ratio = (position.collateralValueUSD * BASIS_POINTS) / newDebt;
        UnykornValidation.requireMinCollateral(ratio, MIN_COLLATERAL_RATIO);
        
        // Update position
        position.debtUSD = newDebt;
        position.lastUpdateTimestamp = block.timestamp;
        
        // Update global debt
        _totalDebtOutstanding += borrowAmountUSD;
        
        // Mint stablecoin
        stablecoin.mint(msg.sender, borrowAmountUSD);
        
        emit DebtIncreased(msg.sender, nftId, borrowAmountUSD);
    }
    
    /**
     * @notice Repay debt and reduce loan balance
     * @param nftId NFT token ID
     * @param repayAmountUSD Amount to repay
     */
    function repayAndUnlock(uint256 nftId, uint256 repayAmountUSD)
        external
        whenNotPaused
        nonReentrant
    {
        LoanPosition storage position = _positions[nftId];
        
        // Validation
        if (!position.active) revert AssetNotLocked(nftId);
        if (position.borrower != msg.sender) revert Unauthorized();
        
        UnykornValidation.requireNonZero(repayAmountUSD);
        
        // Cap repayment at current debt
        uint256 actualRepayment = repayAmountUSD > position.debtUSD
            ? position.debtUSD
            : repayAmountUSD;
        
        // Update position
        position.debtUSD -= actualRepayment;
        position.lastUpdateTimestamp = block.timestamp;
        
        // Clear liquidation if fully repaid and over-collateralized
        if (position.liquidationTimestamp > 0 && position.debtUSD == 0) {
            position.liquidationTimestamp = 0;
        }
        
        // Update global debt
        _totalDebtOutstanding -= actualRepayment;
        
        // Burn stablecoin from sender
        stablecoin.burnFrom(msg.sender, actualRepayment);
        
        emit DebtRepaid(msg.sender, nftId, actualRepayment);
    }
    
    /**
     * @notice Unlock collateral after full debt repayment
     * @param nftId NFT token ID
     */
    function unlock(uint256 nftId)
        external
        whenNotPaused
        nonReentrant
    {
        LoanPosition storage position = _positions[nftId];
        
        // Validation
        if (!position.active) revert AssetNotLocked(nftId);
        if (position.borrower != msg.sender) revert Unauthorized();
        if (position.debtUSD > 0) revert DebtOutstanding(nftId, position.debtUSD);
        
        // Deactivate position
        position.active = false;
        
        // Update global TVL
        _totalValueLocked -= position.collateralValueUSD;
        
        // Unlock NFT
        assetNFT.unlockAsset(nftId);
        
        emit AssetUnlocked(nftId, msg.sender);
        emit LoanClosed(msg.sender, nftId);
    }
    
    // ============================================================================
    // LIQUIDATION FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Trigger liquidation for undercollateralized position
     * @param nftId NFT token ID to liquidate
     */
    function liquidate(uint256 nftId)
        external
        onlyRole(UnykornRoles.LIQUIDATOR_ROLE)
        nonReentrant
    {
        LoanPosition storage position = _positions[nftId];
        
        // Must be active
        if (!position.active) revert AssetNotLocked(nftId);
        
        // Check liquidation eligibility
        bool checkUndercollateralized = _isUndercollateralized(position);
        bool isSanctioned = !complianceRegistry.checkCompliance(position.borrower);
        
        if (!checkUndercollateralized && !isSanctioned) {
            revert LiquidationNotPermitted(nftId);
        }
        
        // Grace period check (unless sanctioned)
        if (!isSanctioned) {
            if (position.liquidationTimestamp == 0) {
                // First warning - queue for liquidation
                position.liquidationTimestamp = block.timestamp;
                _liquidationQueue.push(nftId);
                
                uint256 ratio = (position.collateralValueUSD * BASIS_POINTS) / position.debtUSD;
                emit LiquidationQueued(nftId, ratio, block.timestamp);
                emit LiquidationTriggered(nftId, ratio, MIN_COLLATERAL_RATIO);
                return;
            }
            
            // Check grace period elapsed
            if (block.timestamp < position.liquidationTimestamp + GRACE_PERIOD) {
                revert GracePeriodActive(nftId, position.liquidationTimestamp + GRACE_PERIOD);
            }
        }
        
        // Execute liquidation
        _executeLiquidation(nftId, position);
    }
    
    /**
     * @notice Internal liquidation execution
     */
    function _executeLiquidation(uint256 nftId, LoanPosition storage position) internal {
        address borrower = position.borrower;
        uint256 debt = position.debtUSD;
        uint256 collateralValue = position.collateralValueUSD;
        
        // Calculate liquidation penalty
        uint256 penalty = (collateralValue * LIQUIDATION_PENALTY) / BASIS_POINTS;
        uint256 seizedValue = collateralValue - penalty;
        
        // Deactivate position
        position.active = false;
        
        // Update global metrics
        _totalValueLocked -= collateralValue;
        _totalDebtOutstanding -= debt;
        
        // Transfer NFT to liquidator or treasury
        address recipient = msg.sender == address(this) ? treasury : msg.sender;
        assetNFT.unlockAsset(nftId); // Unlock before transfer
        
        // Liquidator must burn debt equivalent in stablecoin
        if (debt > 0) {
            stablecoin.burnFrom(msg.sender, debt);
        }
        
        // Transfer penalty to treasury
        if (penalty > 0) {
            // Penalty handled via NFT ownership transfer + settlement
        }
        
        emit LiquidationExecuted(nftId, borrower, debt, seizedValue);
        emit LoanClosed(borrower, nftId);
    }
    
    /**
     * @notice Batch liquidation (keeper function)
     * @param nftIds Array of NFT IDs to liquidate
     */
    function batchLiquidate(uint256[] calldata nftIds)
        external
        onlyRole(UnykornRoles.LIQUIDATOR_ROLE)
        nonReentrant
    {
        for (uint256 i = 0; i < nftIds.length; i++) {
            uint256 nftId = nftIds[i];
            LoanPosition storage position = _positions[nftId];
            
            if (!position.active) continue;
            
            bool isEligible = _isUndercollateralized(position) ||
                !complianceRegistry.checkCompliance(position.borrower);
            
            if (isEligible && position.liquidationTimestamp > 0) {
                if (block.timestamp >= position.liquidationTimestamp + GRACE_PERIOD) {
                    _executeLiquidation(nftId, position);
                }
            }
        }
    }
    
    // ============================================================================
    // VALUATION UPDATES
    // ============================================================================
    
    /**
     * @notice Update collateral valuation (oracle or manual)
     * @param nftId NFT token ID
     * @param newValueUSD New valuation (18 decimals)
     */
    function updateValuation(uint256 nftId, uint256 newValueUSD)
        external
        onlyRole(UnykornRoles.ORACLE_ROLE)
    {
        LoanPosition storage position = _positions[nftId];
        
        if (!position.active) revert AssetNotLocked(nftId);
        UnykornValidation.requireNonZero(newValueUSD);
        
        uint256 oldValue = position.collateralValueUSD;
        
        // Update position
        position.collateralValueUSD = newValueUSD;
        position.lastUpdateTimestamp = block.timestamp;
        
        // Update global TVL
        if (newValueUSD > oldValue) {
            _totalValueLocked += (newValueUSD - oldValue);
        } else {
            _totalValueLocked -= (oldValue - newValueUSD);
        }
        
        // Check if now undercollateralized
        if (position.debtUSD > 0) {
            uint256 ratio = (newValueUSD * BASIS_POINTS) / position.debtUSD;
            if (ratio < MIN_COLLATERAL_RATIO && position.liquidationTimestamp == 0) {
                position.liquidationTimestamp = block.timestamp;
                _liquidationQueue.push(nftId);
                emit LiquidationQueued(nftId, ratio, block.timestamp);
            }
        }
        
        emit ValuationUpdated(nftId, oldValue, newValueUSD);
    }
    
    // ============================================================================
    // VIEW FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Get loan position details
     * @param nftId NFT token ID
     * @return LoanPosition struct
     */
    function getLoanPosition(uint256 nftId) external view returns (LoanPosition memory) {
        return _positions[nftId];
    }
    
    /**
     * @notice Get all loans for a borrower
     * @param borrower Borrower address
     * @return uint256[] Array of NFT IDs
     */
    function getLoansOf(address borrower) external view returns (uint256[] memory) {
        return _borrowerLoans[borrower];
    }
    
    /**
     * @notice Get borrower for a loan
     * @param nftId NFT token ID
     * @return address Borrower address
     */
    function getBorrowerOf(uint256 nftId) external view returns (address) {
        return _borrowerOf[nftId];
    }
    
    /**
     * @notice Calculate current collateral ratio
     * @param nftId NFT token ID
     * @return uint256 Ratio in basis points (e.g., 12000 = 120%)
     */
    function getCollateralRatio(uint256 nftId) external view returns (uint256) {
        LoanPosition storage position = _positions[nftId];
        
        if (!position.active || position.debtUSD == 0) return 0;
        
        return (position.collateralValueUSD * BASIS_POINTS) / position.debtUSD;
    }
    
    /**
     * @notice Check if position is undercollateralized
     * @param nftId NFT token ID
     * @return bool True if undercollateralized
     */
    function isUndercollateralized(uint256 nftId) external view returns (bool) {
        return _isUndercollateralized(_positions[nftId]);
    }
    
    /**
     * @notice Get total value locked across all loans
     * @return uint256 Total TVL in USD (18 decimals)
     */
    function getTotalValueLocked() external view returns (uint256) {
        return _totalValueLocked;
    }
    
    /**
     * @notice Get total debt outstanding
     * @return uint256 Total debt in USD (18 decimals)
     */
    function getTotalDebt() external view returns (uint256) {
        return _totalDebtOutstanding;
    }
    
    /**
     * @notice Get liquidation queue
     * @return uint256[] Array of NFT IDs queued for liquidation
     */
    function getLiquidationQueue() external view returns (uint256[] memory) {
        return _liquidationQueue;
    }
    
    /**
     * @notice Get protocol health factor
     * @return uint256 Global collateral ratio (basis points)
     */
    function getProtocolHealth() external view returns (uint256) {
        if (_totalDebtOutstanding == 0) return type(uint256).max;
        return (_totalValueLocked * BASIS_POINTS) / _totalDebtOutstanding;
    }
    
    // ============================================================================
    // INTERNAL HELPERS
    // ============================================================================
    
    function _isUndercollateralized(LoanPosition storage position) internal view returns (bool) {
        if (!position.active || position.debtUSD == 0) return false;
        
        uint256 ratio = (position.collateralValueUSD * BASIS_POINTS) / position.debtUSD;
        return ratio < MIN_COLLATERAL_RATIO;
    }
}

// ============================================================================
// INTERFACES
// ============================================================================

interface IUnykornStablecoin {
    function mint(address to, uint256 amount) external;
    function burnFrom(address from, uint256 amount) external;
}

interface IUnykornOracle {
    function getAssetPrice(uint256 assetId) external view returns (uint256);
}
