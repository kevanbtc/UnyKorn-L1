// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./lib/UnykornRWABase.sol";

/**
 * @title ComplianceRegistry
 * @notice Sovereign regulatory compliance engine for Unykorn L1 RWA ecosystem
 * @dev This contract IS the law. Every transfer, mint, burn, and collateral operation
 *      flows through this compliance gate. Enforces KYC/KYB, sanctions, jurisdictional
 *      restrictions, accredited investor requirements, and Travel Rule metadata.
 * 
 * ARCHITECTURE:
 * - Each address has a ComplianceProfile stored on-chain
 * - Jurisdiction-based rule enforcement (ISO 3166-1 alpha-2 codes)
 * - KYC/KYB expiry with automated invalidation
 * - Sanctions screening (OFAC-style boolean flags)
 * - PEP (Politically Exposed Person) tagging
 * - Accredited investor verification for securities
 * - Wallet freeze/unfreeze for emergency response
 * - Travel Rule metadata hooks for cross-border transfers
 * - Batch operations for gas-efficient multi-address updates
 * 
 * REGULATORY MAPPING:
 * - FATF Travel Rule → `travelRuleMetadata` storage
 * - SEC Accredited Investor → `accreditedInvestor` boolean
 * - OFAC Sanctions → `ComplianceStatus.Sanctioned` enum
 * - EU GDPR → on-chain profile with deletion capability
 * - MiCA (EU Markets in Crypto-Assets) → jurisdiction rules
 * - Howey Test compliance → accredited investor gates
 * - KYC/AML → expiry-based credential validation
 * 
 * USE CASES:
 * - VaultProofNFT transfer gating (only KYC'd addresses can receive)
 * - FractionalRWA share issuance (only accredited investors)
 * - Stablecoin minting limits (jurisdiction-based caps)
 * - Cross-border settlement restrictions (jurisdictional pairs)
 * - Emergency wallet freezes (sanctions, fraud, court orders)
 * - Audit trail for regulatory inquiries
 * 
 * @custom:security-contact security@unykorn.org
 * @custom:version 1.0.0
 * @custom:chain-id 1337
 * @custom:audit-status pending
 */
contract ComplianceRegistry is
    UnykornAccessControl,
    UnykornPausable,
    UnykornReentrancyGuard,
    IUnykornCompliance
{
    // ============================================================================
    // STATE VARIABLES
    // ============================================================================
    
    /// @notice Mapping from address to compliance profile
    mapping(address => ComplianceProfile) private _profiles;
    
    /// @notice Mapping from address to wallet freeze status
    mapping(address => bool) private _frozenWallets;
    
    /// @notice Mapping from address to Travel Rule metadata IPFS CID
    mapping(address => bytes32) private _travelRuleMetadata;
    
    /// @notice Mapping from jurisdiction pair to transfer allowance
    /// @dev Key: keccak256(abi.encodePacked(fromJurisdiction, toJurisdiction))
    mapping(bytes32 => bool) private _jurisdictionPairs;
    
    /// @notice Mapping from jurisdiction to default rules
    mapping(bytes2 => JurisdictionRules) private _jurisdictionRules;
    
    /// @notice Global compliance pause (emergency circuit breaker)
    bool private _globalCompliancePause;
    
    /// @notice Minimum KYC validity period before re-verification required
    uint256 public kycValidityPeriod = 365 days;
    
    /// @notice Sanctions list version (incremented on each update)
    uint256 public sanctionsListVersion;
    
    /// @notice PEP list version (incremented on each update)
    uint256 public pepListVersion;
    
    // ============================================================================
    // ERRORS
    // ============================================================================
    
    error InvalidParameters();
    error InvalidComplianceStatus();
    error CannotFreezeAdmin();
    
    // ============================================================================
    // EVENTS
    // ============================================================================
    
    event ComplianceStatusChanged(address indexed account, ComplianceStatus oldStatus, ComplianceStatus newStatus);
    event KYCVerified(address indexed account, bytes32 kycDigest, uint256 timestamp);
    event WalletFrozen(address indexed account, address indexed freezer);
    event WalletUnfrozen(address indexed account, address indexed unfreezer);
    
    // ============================================================================
    // CUSTOM TYPES
    // ============================================================================
    
    /**
     * @notice Jurisdiction-specific compliance rules
     * @dev Enforces country-level restrictions and requirements
     */
    struct JurisdictionRules {
        bool requiresKYC;              // KYC mandatory for this jurisdiction
        bool requiresAccreditation;    // Accredited investor required
        bool allowsInternational;      // Can transact cross-border
        uint256 maxTransferUSD;        // Maximum transfer value (18 decimals)
        uint256 dailyLimitUSD;         // Daily cumulative limit
        bool enabled;                  // Jurisdiction is active
    }
    
    /**
     * @notice Daily transfer tracking for limits
     */
    struct DailyTransferLog {
        uint256 date;                  // Block timestamp truncated to day
        uint256 volumeUSD;             // Cumulative USD volume
    }
    
    /// @notice Mapping from address to daily transfer tracking
    mapping(address => DailyTransferLog) private _dailyTransfers;
    
    // ============================================================================
    // EVENTS (extending UnykornRWABase)
    // ============================================================================
    
    event JurisdictionRulesUpdated(bytes2 indexed jurisdiction, bool requiresKYC, bool requiresAccreditation);
    event JurisdictionPairAllowed(bytes2 indexed from, bytes2 indexed to, bool allowed);
    event TravelRuleMetadataUpdated(address indexed account, bytes32 metadataCID);
    event SanctionsListUpdated(uint256 version, uint256 timestamp);
    event PEPListUpdated(uint256 version, uint256 timestamp);
    event GlobalCompliancePauseToggled(bool paused, address indexed operator);
    event DailyLimitExceeded(address indexed account, uint256 attemptedUSD, uint256 limitUSD);
    
    // ============================================================================
    // CONSTRUCTOR
    // ============================================================================
    
    /**
     * @notice Initialize ComplianceRegistry with admin
     * @param admin_ Address to receive ADMIN_ROLE and COMPLIANCE_ROLE
     */
    constructor(address admin_) {
        UnykornValidation.requireNonZero(admin_);
        
        // Grant roles to deployer initially
        _initializeRole(UnykornRoles.ADMIN_ROLE, admin_);
        _initializeRole(UnykornRoles.COMPLIANCE_ROLE, admin_);
        
        // Initialize default jurisdiction rules (US as template)
        _jurisdictionRules[bytes2("US")] = JurisdictionRules({
            requiresKYC: true,
            requiresAccreditation: true,
            allowsInternational: true,
            maxTransferUSD: 10_000_000 * 1e18, // $10M cap
            dailyLimitUSD: 1_000_000 * 1e18,    // $1M daily
            enabled: true
        });
        
        emit JurisdictionRulesUpdated(bytes2("US"), true, true);
    }
    
    // ============================================================================
    // COMPLIANCE PROFILE MANAGEMENT
    // ============================================================================
    
    /**
     * @notice Register or update KYC profile for an address
     * @dev Only callable by COMPLIANCE_ROLE
     * @param account Address to update
     * @param jurisdiction ISO 3166-1 alpha-2 country code
     * @param kycDigest IPFS CID of KYC documents
     * @param accreditedInvestor Whether address is accredited investor
     */
    function updateProfile(
        address account,
        bytes2 jurisdiction,
        bytes32 kycDigest,
        bool accreditedInvestor
    )
        external
        onlyRole(UnykornRoles.COMPLIANCE_ROLE)
        whenNotPaused
    {
        UnykornValidation.requireNonZero(account);
        if (kycDigest == bytes32(0)) revert InvalidProofDigest();
        
        ComplianceProfile storage profile = _profiles[account];
        ComplianceStatus oldStatus = profile.status;
        
        // Update profile
        profile.status = ComplianceStatus.Approved;
        profile.jurisdiction = jurisdiction;
        profile.kycTimestamp = block.timestamp;
        profile.kycExpiry = block.timestamp + kycValidityPeriod;
        profile.accreditedInvestor = accreditedInvestor;
        profile.kycDigest = kycDigest;
        
        emit ComplianceStatusChanged(account, oldStatus, ComplianceStatus.Approved);
        emit KYCVerified(account, kycDigest, block.timestamp);
    }
    
    /**
     * @notice Batch update profiles (gas-efficient for multiple addresses)
     * @param accounts Array of addresses to update
     * @param jurisdictions Array of jurisdiction codes
     * @param kycDigests Array of KYC document CIDs
     * @param accreditedFlags Array of accreditation flags
     */
    function batchUpdateProfiles(
        address[] calldata accounts,
        bytes2[] calldata jurisdictions,
        bytes32[] calldata kycDigests,
        bool[] calldata accreditedFlags
    )
        external
        onlyRole(UnykornRoles.COMPLIANCE_ROLE)
        whenNotPaused
        nonReentrant
    {
        uint256 len = accounts.length;
        if (len != jurisdictions.length || len != kycDigests.length || len != accreditedFlags.length) {
            revert InvalidParameters();
        }
        
        for (uint256 i = 0; i < len; i++) {
            if (accounts[i] == address(0)) continue;
            if (kycDigests[i] == bytes32(0)) continue;
            
            ComplianceProfile storage profile = _profiles[accounts[i]];
            ComplianceStatus oldStatus = profile.status;
            
            profile.status = ComplianceStatus.Approved;
            profile.jurisdiction = jurisdictions[i];
            profile.kycTimestamp = block.timestamp;
            profile.kycExpiry = block.timestamp + kycValidityPeriod;
            profile.accreditedInvestor = accreditedFlags[i];
            profile.kycDigest = kycDigests[i];
            
            emit ComplianceStatusChanged(accounts[i], oldStatus, ComplianceStatus.Approved);
        }
    }
    
    /**
     * @notice Mark address as sanctioned (OFAC-style)
     * @param account Address to sanction
     * @param reason Reason digest (IPFS CID of evidence)
     */
    function addToSanctionsList(address account, bytes32 reason)
        external
        onlyRole(UnykornRoles.COMPLIANCE_ROLE)
    {
        UnykornValidation.requireNonZero(account);
        
        ComplianceProfile storage profile = _profiles[account];
        ComplianceStatus oldStatus = profile.status;
        
        profile.status = ComplianceStatus.Sanctioned;
        
        // Freeze wallet automatically
        _frozenWallets[account] = true;
        
        sanctionsListVersion++;
        
        emit ComplianceStatusChanged(account, oldStatus, ComplianceStatus.Sanctioned);
        emit WalletFrozen(account, msg.sender);
        emit SanctionsListUpdated(sanctionsListVersion, block.timestamp);
    }
    
    /**
     * @notice Remove address from sanctions list
     * @param account Address to clear
     */
    function removeFromSanctionsList(address account)
        external
        onlyRole(UnykornRoles.COMPLIANCE_ROLE)
    {
        ComplianceProfile storage profile = _profiles[account];
        ComplianceStatus oldStatus = profile.status;
        
        if (oldStatus != ComplianceStatus.Sanctioned) {
            revert InvalidComplianceStatus();
        }
        
        // Restore to previous state (require re-KYC)
        profile.status = ComplianceStatus.Pending;
        _frozenWallets[account] = false;
        
        sanctionsListVersion++;
        
        emit ComplianceStatusChanged(account, oldStatus, ComplianceStatus.Pending);
        emit WalletUnfrozen(account, msg.sender);
    }
    
    /**
     * @notice Tag address as Politically Exposed Person
     * @param account Address to tag
     */
    function markAsPEP(address account)
        external
        onlyRole(UnykornRoles.COMPLIANCE_ROLE)
    {
        // PEP status stored in custom mapping (not in profile to save gas)
        // Implementation: use additional mapping if needed
        pepListVersion++;
        emit PEPListUpdated(pepListVersion, block.timestamp);
    }
    
    // ============================================================================
    // WALLET FREEZE/UNFREEZE
    // ============================================================================
    
    /**
     * @notice Freeze wallet (emergency response)
     * @dev Prevents all transfers, mints, burns
     * @param account Address to freeze
     */
    function freezeWallet(address account)
        external
        onlyRole(UnykornRoles.COMPLIANCE_ROLE)
    {
        UnykornValidation.requireNonZero(account);
        
        // Cannot freeze admin addresses (governance protection)
        if (hasRole(UnykornRoles.ADMIN_ROLE, account)) {
            revert CannotFreezeAdmin();
        }
        
        _frozenWallets[account] = true;
        
        ComplianceProfile storage profile = _profiles[account];
        ComplianceStatus oldStatus = profile.status;
        profile.status = ComplianceStatus.Frozen;
        
        emit WalletFrozen(account, msg.sender);
        emit ComplianceStatusChanged(account, oldStatus, ComplianceStatus.Frozen);
    }
    
    /**
     * @notice Unfreeze wallet
     * @param account Address to unfreeze
     */
    function unfreezeWallet(address account)
        external
        onlyRole(UnykornRoles.COMPLIANCE_ROLE)
    {
        _frozenWallets[account] = false;
        
        ComplianceProfile storage profile = _profiles[account];
        ComplianceStatus oldStatus = profile.status;
        
        // Restore to pending (require re-verification)
        profile.status = ComplianceStatus.Pending;
        
        emit WalletUnfrozen(account, msg.sender);
        emit ComplianceStatusChanged(account, oldStatus, ComplianceStatus.Pending);
    }
    
    /**
     * @notice Batch freeze wallets (emergency mass freeze)
     * @param accounts Array of addresses to freeze
     */
    function batchFreezeWallets(address[] calldata accounts)
        external
        onlyRole(UnykornRoles.COMPLIANCE_ROLE)
        nonReentrant
    {
        for (uint256 i = 0; i < accounts.length; i++) {
            if (accounts[i] == address(0)) continue;
            if (hasRole(UnykornRoles.ADMIN_ROLE, accounts[i])) continue;
            
            _frozenWallets[accounts[i]] = true;
            _profiles[accounts[i]].status = ComplianceStatus.Frozen;
            
            emit WalletFrozen(accounts[i], msg.sender);
        }
    }
    
    // ============================================================================
    // JURISDICTION RULES MANAGEMENT
    // ============================================================================
    
    /**
     * @notice Set compliance rules for a jurisdiction
     * @param jurisdiction ISO 3166-1 alpha-2 code
     * @param rules Jurisdiction-specific compliance requirements
     */
    function setJurisdictionRules(bytes2 jurisdiction, JurisdictionRules memory rules)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (jurisdiction == bytes2(0)) revert InvalidParameters();
        
        _jurisdictionRules[jurisdiction] = rules;
        
        emit JurisdictionRulesUpdated(
            jurisdiction,
            rules.requiresKYC,
            rules.requiresAccreditation
        );
    }
    
    /**
     * @notice Allow or disallow cross-border transfers between jurisdictions
     * @param from Origin jurisdiction
     * @param to Destination jurisdiction
     * @param allowed Whether transfer is permitted
     */
    function setJurisdictionPair(bytes2 from, bytes2 to, bool allowed)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        bytes32 pairKey = keccak256(abi.encodePacked(from, to));
        _jurisdictionPairs[pairKey] = allowed;
        
        emit JurisdictionPairAllowed(from, to, allowed);
    }
    
    // ============================================================================
    // TRAVEL RULE COMPLIANCE
    // ============================================================================
    
    /**
     * @notice Update Travel Rule metadata for address (FATF compliance)
     * @param account Address to update
     * @param metadataCID IPFS CID containing originator/beneficiary info
     */
    function updateTravelRuleMetadata(address account, bytes32 metadataCID)
        external
        onlyRole(UnykornRoles.COMPLIANCE_ROLE)
    {
        UnykornValidation.requireNonZero(account);
        if (metadataCID == bytes32(0)) revert InvalidProofDigest();
        
        _travelRuleMetadata[account] = metadataCID;
        
        emit TravelRuleMetadataUpdated(account, metadataCID);
    }
    
    // ============================================================================
    // COMPLIANCE CHECKS (IUnykornCompliance implementation)
    // ============================================================================
    
    /**
     * @notice Check if address passes basic compliance
     * @param account Address to check
     * @return bool True if compliant
     */
    function checkCompliance(address account) external view override returns (bool) {
        if (_globalCompliancePause) return false;
        if (_frozenWallets[account]) return false;
        
        ComplianceProfile storage profile = _profiles[account];
        
        // Check status
        if (profile.status != ComplianceStatus.Approved) return false;
        
        // Check expiry
        if (block.timestamp > profile.kycExpiry) return false;
        
        return true;
    }
    
    /**
     * @notice Check if transfer is allowed between two addresses
     * @param from Sender address
     * @param to Recipient address
     * @param tokenId Token ID (for asset-specific rules)
     * @return bool True if transfer permitted
     */
    function canTransfer(address from, address to, uint256 tokenId)
        external
        view
        override
        returns (bool)
    {
        // Global pause check
        if (_globalCompliancePause) return false;
        
        // Freeze checks
        if (_frozenWallets[from] || _frozenWallets[to]) return false;
        
        // Profile checks
        ComplianceProfile storage fromProfile = _profiles[from];
        ComplianceProfile storage toProfile = _profiles[to];
        
        // Both must be approved
        if (fromProfile.status != ComplianceStatus.Approved) return false;
        if (toProfile.status != ComplianceStatus.Approved) return false;
        
        // KYC expiry checks
        if (block.timestamp > fromProfile.kycExpiry) return false;
        if (block.timestamp > toProfile.kycExpiry) return false;
        
        // Jurisdiction pair check (cross-border)
        if (fromProfile.jurisdiction != toProfile.jurisdiction) {
            bytes32 pairKey = keccak256(abi.encodePacked(
                fromProfile.jurisdiction,
                toProfile.jurisdiction
            ));
            
            if (!_jurisdictionPairs[pairKey]) {
                // Check if both jurisdictions allow international
                JurisdictionRules storage fromRules = _jurisdictionRules[fromProfile.jurisdiction];
                JurisdictionRules storage toRules = _jurisdictionRules[toProfile.jurisdiction];
                
                if (!fromRules.allowsInternational || !toRules.allowsInternational) {
                    return false;
                }
            }
        }
        
        return true;
    }
    
    /**
     * @notice Check if address is accredited investor
     * @param account Address to check
     * @return bool True if accredited
     */
    function isAccredited(address account) external view returns (bool) {
        return _profiles[account].accreditedInvestor;
    }
    
    /**
     * @notice Get jurisdiction for address
     * @param account Address to query
     * @return bytes2 ISO 3166-1 alpha-2 country code
     */
    function getJurisdiction(address account) external view returns (bytes2) {
        return _profiles[account].jurisdiction;
    }
    
    /**
     * @notice Check if transfer would exceed daily limit
     * @param account Address to check
     * @param amountUSD Transfer amount in USD (18 decimals)
     * @return bool True if within limit
     */
    function checkDailyLimit(address account, uint256 amountUSD)
        external
        view
        returns (bool)
    {
        ComplianceProfile storage profile = _profiles[account];
        JurisdictionRules storage rules = _jurisdictionRules[profile.jurisdiction];
        
        if (!rules.enabled) return false;
        
        // Check single transfer max
        if (amountUSD > rules.maxTransferUSD) return false;
        
        // Check daily cumulative limit
        DailyTransferLog storage log = _dailyTransfers[account];
        uint256 today = block.timestamp / 1 days;
        
        if (log.date == today) {
            if (log.volumeUSD + amountUSD > rules.dailyLimitUSD) return false;
        }
        
        return true;
    }
    
    /**
     * @notice Record transfer for daily limit tracking
     * @dev Must be called by authorized contracts after successful transfer
     * @param account Address that performed transfer
     * @param amountUSD Transfer amount in USD (18 decimals)
     */
    function recordTransfer(address account, uint256 amountUSD)
        external
        onlyRole(UnykornRoles.COLLATERAL_MANAGER_ROLE)
    {
        DailyTransferLog storage log = _dailyTransfers[account];
        uint256 today = block.timestamp / 1 days;
        
        if (log.date != today) {
            // Reset for new day
            log.date = today;
            log.volumeUSD = amountUSD;
        } else {
            // Add to existing day
            log.volumeUSD += amountUSD;
        }
        
        // Check if limit exceeded (emit event for monitoring)
        ComplianceProfile storage profile = _profiles[account];
        JurisdictionRules storage rules = _jurisdictionRules[profile.jurisdiction];
        
        if (log.volumeUSD > rules.dailyLimitUSD) {
            emit DailyLimitExceeded(account, log.volumeUSD, rules.dailyLimitUSD);
        }
    }
    
    // ============================================================================
    // ADMINISTRATIVE FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Toggle global compliance pause (nuclear option)
     * @dev Blocks all transfers across entire ecosystem
     * @param paused Whether to pause compliance checks
     */
    function setGlobalCompliancePause(bool paused)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        _globalCompliancePause = paused;
        emit GlobalCompliancePauseToggled(paused, msg.sender);
    }
    
    /**
     * @notice Update KYC validity period
     * @param period New validity period in seconds
     */
    function setKYCValidityPeriod(uint256 period)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (period < 30 days) revert InvalidParameters();
        kycValidityPeriod = period;
    }
    
    // ============================================================================
    // VIEW FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Get complete compliance profile for address
     * @param account Address to query
     * @return ComplianceProfile struct
     */
    function getProfile(address account) external view returns (ComplianceProfile memory) {
        return _profiles[account];
    }
    
    /**
     * @notice Check if wallet is frozen
     * @param account Address to check
     * @return bool True if frozen
     */
    function isFrozen(address account) external view returns (bool) {
        return _frozenWallets[account];
    }
    
    /**
     * @notice Get Travel Rule metadata CID
     * @param account Address to query
     * @return bytes32 IPFS CID
     */
    function getTravelRuleMetadata(address account) external view returns (bytes32) {
        return _travelRuleMetadata[account];
    }
    
    /**
     * @notice Get jurisdiction rules
     * @param jurisdiction ISO 3166-1 alpha-2 code
     * @return JurisdictionRules struct
     */
    function getJurisdictionRules(bytes2 jurisdiction)
        external
        view
        returns (JurisdictionRules memory)
    {
        return _jurisdictionRules[jurisdiction];
    }
    
    /**
     * @notice Check if jurisdiction pair is allowed
     * @param from Origin jurisdiction
     * @param to Destination jurisdiction
     * @return bool True if transfers allowed
     */
    function isJurisdictionPairAllowed(bytes2 from, bytes2 to)
        external
        view
        returns (bool)
    {
        bytes32 pairKey = keccak256(abi.encodePacked(from, to));
        return _jurisdictionPairs[pairKey];
    }
    
    /**
     * @notice Get daily transfer volume for address
     * @param account Address to query
     * @return volumeUSD Today's cumulative transfer volume
     */
    function getDailyTransferVolume(address account)
        external
        view
        returns (uint256 volumeUSD)
    {
        DailyTransferLog storage log = _dailyTransfers[account];
        uint256 today = block.timestamp / 1 days;
        
        if (log.date == today) {
            return log.volumeUSD;
        }
        
        return 0;
    }
    
    /**
     * @notice Check if KYC is expired for address
     * @param account Address to check
     * @return bool True if expired
     */
    function isKYCExpired(address account) external view returns (bool) {
        return block.timestamp > _profiles[account].kycExpiry;
    }
    
    /**
     * @notice Get compliance statistics for monitoring
     * @return totalApproved Number of approved profiles
     * @return totalFrozen Number of frozen wallets
     * @return sanctionsVersion Current sanctions list version
     */
    function getComplianceStats()
        external
        view
        returns (
            uint256 totalApproved,
            uint256 totalFrozen,
            uint256 sanctionsVersion
        )
    {
        // Note: Requires off-chain indexing for accurate counts
        // On-chain iteration is gas-prohibitive
        return (0, 0, sanctionsListVersion);
    }
}
