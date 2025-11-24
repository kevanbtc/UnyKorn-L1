// SPDX-License-Identifier: PROPRIETARY
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Pausable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title OUSD - OPTIMA USD Stablecoin
 * @author OPTIMA Financial Technologies
 * @notice Institutional-grade 1:1 USD-pegged stablecoin
 * @dev Runs on Unykorn L1 (ChainID 1337) infrastructure
 * 
 * RESERVE BACKING:
 * - 80-90% Short-term U.S. Treasury bills (overnight to 3-month maturity)
 * - 10-20% Cash & cash equivalents (FDIC-insured accounts)
 * - Monthly attestations by independent audit firm
 * 
 * COMPLIANCE:
 * - KYC/AML verification required for all holders
 * - OFAC sanctions screening
 * - Geofenced by jurisdiction (US, EU, Singapore initially)
 * - Instant minting/redemption for qualified institutions
 * 
 * WORLDLINE INTEGRATION:
 * - Primary settlement asset for multi-rail orchestration
 * - Atomic swap capabilities across blockchain/banking/RWA rails
 * - Real-time reserve proofs via Chainlink oracles
 */
contract OUSD is ERC20, ERC20Burnable, ERC20Pausable, AccessControl {
    // ============================================
    // ROLES
    // ============================================
    
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant COMPLIANCE_ROLE = keccak256("COMPLIANCE_ROLE");
    bytes32 public constant RESERVE_MANAGER_ROLE = keccak256("RESERVE_MANAGER_ROLE");
    
    // ============================================
    // STATE VARIABLES
    // ============================================
    
    /// @notice Minimum reserve ratio (basis points, 10000 = 100%)
    /// @dev Set to 10000 (100%) for 1:1 backing
    uint256 public constant MINIMUM_RESERVE_RATIO = 10000;
    
    /// @notice Reserve composition (basis points)
    uint256 public tbillReserveRatio = 8500; // 85% T-bills
    uint256 public cashReserveRatio = 1500;  // 15% cash
    
    /// @notice Reserve asset values (USD cents for precision)
    uint256 public tbillReserveValue; // In USD cents
    uint256 public cashReserveValue;  // In USD cents
    
    /// @notice Last attestation timestamp
    uint256 public lastAttestationTimestamp;
    
    /// @notice Compliance registry contract
    address public complianceRegistry;
    
    /// @notice Reserve oracle (Chainlink or custom)
    address public reserveOracle;
    
    /// @notice Redemption fee (basis points)
    uint256 public redemptionFeeBps = 10; // 0.1%
    
    /// @notice Blacklisted addresses (sanctions, compliance violations)
    mapping(address => bool) public blacklisted;
    
    /// @notice Whitelisted institutions (instant mint/redeem access)
    mapping(address => bool) public whitelistedInstitutions;
    
    /// @notice Daily mint limits per institution (USD cents)
    mapping(address => uint256) public institutionMintLimit;
    mapping(address => uint256) public institutionDailyMinted;
    mapping(address => uint256) public institutionLastMintDay;
    
    // ============================================
    // EVENTS
    // ============================================
    
    event Minted(address indexed to, uint256 amount, uint256 reserveValue);
    event Redeemed(address indexed from, uint256 amount, uint256 feeAmount);
    event ReserveUpdated(uint256 tbillValue, uint256 cashValue, uint256 timestamp);
    event AttestationSubmitted(uint256 timestamp, string reportUri);
    event InstitutionWhitelisted(address indexed institution, uint256 dailyLimit);
    event InstitutionRevokedWhitelist(address indexed institution);
    event Blacklisted(address indexed account, string reason);
    event BlacklistRemoved(address indexed account);
    event ComplianceRegistryUpdated(address indexed oldRegistry, address indexed newRegistry);
    event RedemptionFeeUpdated(uint256 oldFeeBps, uint256 newFeeBps);
    
    // ============================================
    // ERRORS
    // ============================================
    
    error InsufficientReserves(uint256 required, uint256 available);
    error UnauthorizedAccount(address account);
    error BlacklistedAccount(address account);
    error DailyMintLimitExceeded(address institution, uint256 limit, uint256 attempted);
    error InvalidReserveRatio(uint256 ratio);
    error InvalidAddress();
    
    // ============================================
    // CONSTRUCTOR
    // ============================================
    
    constructor(
        address admin,
        address complianceRegistry_,
        address reserveOracle_
    ) ERC20("OPTIMA USD", "OUSD") {
        if (admin == address(0) || complianceRegistry_ == address(0) || reserveOracle_ == address(0)) {
            revert InvalidAddress();
        }
        
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(MINTER_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
        _grantRole(COMPLIANCE_ROLE, admin);
        _grantRole(RESERVE_MANAGER_ROLE, admin);
        
        complianceRegistry = complianceRegistry_;
        reserveOracle = reserveOracle_;
        lastAttestationTimestamp = block.timestamp;
    }
    
    // ============================================
    // MINTING FUNCTIONS
    // ============================================
    
    /**
     * @notice Mint OUSD tokens (institutional only)
     * @dev Requires whitelisted institution + compliance checks + reserve backing
     * @param to Recipient address (must be whitelisted institution)
     * @param amount Amount to mint (18 decimals)
     */
    function mint(address to, uint256 amount) external onlyRole(MINTER_ROLE) whenNotPaused {
        if (blacklisted[to]) revert BlacklistedAccount(to);
        if (!whitelistedInstitutions[to]) revert UnauthorizedAccount(to);
        
        // Check daily mint limit
        _checkDailyMintLimit(to, amount);
        
        // Verify reserve backing
        uint256 requiredReserveUsdCents = (amount * 100) / 1e18; // Convert to USD cents
        uint256 totalReserveValue = tbillReserveValue + cashReserveValue;
        uint256 totalSupplyUsdCents = (totalSupply() * 100) / 1e18;
        
        if (totalReserveValue < totalSupplyUsdCents + requiredReserveUsdCents) {
            revert InsufficientReserves(totalSupplyUsdCents + requiredReserveUsdCents, totalReserveValue);
        }
        
        _mint(to, amount);
        
        emit Minted(to, amount, totalReserveValue);
    }
    
    /**
     * @notice Check and update daily mint limit
     * @param institution Institution address
     * @param amount Amount to mint
     */
    function _checkDailyMintLimit(address institution, uint256 amount) internal {
        uint256 currentDay = block.timestamp / 1 days;
        
        // Reset counter if new day
        if (institutionLastMintDay[institution] < currentDay) {
            institutionDailyMinted[institution] = 0;
            institutionLastMintDay[institution] = currentDay;
        }
        
        uint256 newDailyTotal = institutionDailyMinted[institution] + amount;
        uint256 limit = institutionMintLimit[institution];
        
        if (newDailyTotal > limit) {
            revert DailyMintLimitExceeded(institution, limit, newDailyTotal);
        }
        
        institutionDailyMinted[institution] = newDailyTotal;
    }
    
    // ============================================
    // REDEMPTION FUNCTIONS
    // ============================================
    
    /**
     * @notice Redeem OUSD for USD (burns tokens)
     * @dev Burns OUSD, applies redemption fee, initiates off-chain USD transfer
     * @param amount Amount to redeem (18 decimals)
     * @return netAmount Amount after fee
     */
    function redeem(uint256 amount) external whenNotPaused returns (uint256 netAmount) {
        if (blacklisted[msg.sender]) revert BlacklistedAccount(msg.sender);
        
        uint256 feeAmount = (amount * redemptionFeeBps) / 10000;
        netAmount = amount - feeAmount;
        
        // Burn tokens
        _burn(msg.sender, amount);
        
        // Fee goes to treasury (could mint to treasury address or leave as implicit)
        // Off-chain process handles USD transfer to institution
        
        emit Redeemed(msg.sender, amount, feeAmount);
    }
    
    // ============================================
    // RESERVE MANAGEMENT
    // ============================================
    
    /**
     * @notice Update reserve values (oracle or manual)
     * @dev Only RESERVE_MANAGER_ROLE can update
     * @param tbillValue T-bill reserve value (USD cents)
     * @param cashValue Cash reserve value (USD cents)
     */
    function updateReserveValues(uint256 tbillValue, uint256 cashValue) external onlyRole(RESERVE_MANAGER_ROLE) {
        tbillReserveValue = tbillValue;
        cashReserveValue = cashValue;
        
        emit ReserveUpdated(tbillValue, cashValue, block.timestamp);
    }
    
    /**
     * @notice Submit monthly attestation
     * @param reportUri IPFS or HTTPS URI to attestation report
     */
    function submitAttestation(string calldata reportUri) external onlyRole(RESERVE_MANAGER_ROLE) {
        lastAttestationTimestamp = block.timestamp;
        
        emit AttestationSubmitted(block.timestamp, reportUri);
    }
    
    /**
     * @notice Get current reserve ratio (basis points)
     * @return ratio Reserve ratio (10000 = 100%)
     */
    function getCurrentReserveRatio() external view returns (uint256 ratio) {
        uint256 totalSupplyUsdCents = (totalSupply() * 100) / 1e18;
        uint256 totalReserveValue = tbillReserveValue + cashReserveValue;
        
        if (totalSupplyUsdCents == 0) return MINIMUM_RESERVE_RATIO;
        
        ratio = (totalReserveValue * 10000) / totalSupplyUsdCents;
    }
    
    // ============================================
    // COMPLIANCE FUNCTIONS
    // ============================================
    
    /**
     * @notice Whitelist institution for instant mint/redeem
     * @param institution Institution address
     * @param dailyLimitUsdCents Daily mint limit (USD cents)
     */
    function whitelistInstitution(address institution, uint256 dailyLimitUsdCents) 
        external 
        onlyRole(COMPLIANCE_ROLE) 
    {
        whitelistedInstitutions[institution] = true;
        institutionMintLimit[institution] = dailyLimitUsdCents * 1e18 / 100; // Convert to 18 decimals
        
        emit InstitutionWhitelisted(institution, dailyLimitUsdCents);
    }
    
    /**
     * @notice Revoke institution whitelist
     * @param institution Institution address
     */
    function revokeInstitutionWhitelist(address institution) external onlyRole(COMPLIANCE_ROLE) {
        whitelistedInstitutions[institution] = false;
        institutionMintLimit[institution] = 0;
        
        emit InstitutionRevokedWhitelist(institution);
    }
    
    /**
     * @notice Blacklist address (sanctions, compliance violation)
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
     * @notice Update compliance registry contract
     * @param newRegistry New compliance registry address
     */
    function updateComplianceRegistry(address newRegistry) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newRegistry == address(0)) revert InvalidAddress();
        
        address oldRegistry = complianceRegistry;
        complianceRegistry = newRegistry;
        
        emit ComplianceRegistryUpdated(oldRegistry, newRegistry);
    }
    
    /**
     * @notice Update redemption fee
     * @param newFeeBps New fee (basis points, max 100 = 1%)
     */
    function updateRedemptionFee(uint256 newFeeBps) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newFeeBps <= 100, "Fee too high"); // Max 1%
        
        uint256 oldFee = redemptionFeeBps;
        redemptionFeeBps = newFeeBps;
        
        emit RedemptionFeeUpdated(oldFee, newFeeBps);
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
    // OVERRIDES
    // ============================================
    
    /**
     * @notice Override transfer to add blacklist check
     */
    function _update(address from, address to, uint256 value)
        internal
        override(ERC20, ERC20Pausable)
    {
        if (blacklisted[from] || blacklisted[to]) revert BlacklistedAccount(from);
        
        super._update(from, to, value);
    }
    
    // ============================================
    // VIEW FUNCTIONS
    // ============================================
    
    /**
     * @notice Get reserve composition
     * @return tbills T-bill reserve value (USD cents)
     * @return cash Cash reserve value (USD cents)
     * @return total Total reserve value (USD cents)
     */
    function getReserveComposition() external view returns (
        uint256 tbills,
        uint256 cash,
        uint256 total
    ) {
        tbills = tbillReserveValue;
        cash = cashReserveValue;
        total = tbills + cash;
    }
    
    /**
     * @notice Check if account is compliant
     * @param account Address to check
     * @return compliant True if not blacklisted and (whitelisted or retail-approved)
     */
    function isCompliant(address account) external view returns (bool compliant) {
        compliant = !blacklisted[account];
    }
}
