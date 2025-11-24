// SPDX-License-Identifier: PROPRIETARY
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title ComplianceRegistry
 * @notice Master compliance registry for institutional KYC/AML enforcement
 * @dev Central registry coordinating KYC levels, sanctions checks, and compliance status
 * 
 * INSTITUTIONAL VOCABULARY:
 * - "Compliance Status" = Current regulatory standing (not historical record)
 * - "Whitelist" = Pre-approved entities (not post-trade approval)
 * - "Blacklist" = Prohibited entities (sanctions, fraud, regulatory action)
 * - "Accredited Investor" = Qualified per Reg D 506(c) (income/net worth verification)
 * - "QIB" (Qualified Institutional Buyer) = Rule 144A qualified ($100M+ securities)
 * 
 * OptimaGlobal.ai - Powered by Optima Global Financial and Optima International
 * Built on Unykorn L1 Infrastructure (ChainID 1337)
 */
contract ComplianceRegistry is AccessControl {
    bytes32 public constant COMPLIANCE_ADMIN_ROLE = keccak256("COMPLIANCE_ADMIN_ROLE");
    bytes32 public constant COMPLIANCE_OFFICER_ROLE = keccak256("COMPLIANCE_OFFICER_ROLE");
    bytes32 public constant KYC_PROVIDER_ROLE = keccak256("KYC_PROVIDER_ROLE");

    // KYC levels (institutional tiering)
    enum KYCLevel {
        NONE,           // 0: No KYC verification
        BASIC,          // 1: Basic identity verification (retail)
        ENHANCED,       // 2: Enhanced due diligence (accredited investors)
        INSTITUTIONAL   // 3: Full institutional verification (QIBs, banks)
    }

    // Compliance status
    enum ComplianceStatus {
        PENDING,        // Verification in progress
        APPROVED,       // Fully compliant
        SUSPENDED,      // Temporarily suspended (investigation)
        REVOKED,        // Permanently revoked (sanctions, fraud)
        EXPIRED         // Verification expired (requires renewal)
    }

    // Entity profile
    struct EntityProfile {
        address entity;
        KYCLevel kycLevel;
        ComplianceStatus status;
        bool isAccreditedInvestor;  // Reg D 506(c) qualified
        bool isQIB;                 // Rule 144A qualified ($100M+ securities)
        bool isInstitution;         // Bank, fund, registered institution
        string jurisdiction;        // ISO 3166-1 alpha-2 code
        uint256 verifiedAt;
        uint256 expiresAt;
        address verifiedBy;
        string kycProvider;         // "Chainalysis", "Elliptic", "Sumsub", etc.
        bytes32 kycHash;            // Hash of off-chain KYC documents
    }

    // Compliance violation
    struct ComplianceViolation {
        address entity;
        string violationType;       // "AML_ALERT", "SANCTIONS_HIT", "FRAUD_SUSPECTED"
        string description;
        uint256 reportedAt;
        address reportedBy;
        bool resolved;
    }

    // Storage
    mapping(address => EntityProfile) public entityProfiles;
    mapping(address => bool) public globalWhitelist;  // Pre-approved institutions
    mapping(address => bool) public globalBlacklist;  // Prohibited entities
    mapping(address => ComplianceViolation[]) public entityViolations;
    
    address[] public verifiedEntities;
    address[] public blacklistedEntities;

    // Configuration
    uint256 public kycExpirationPeriod = 365 days; // KYC valid for 1 year
    uint256 public accreditedInvestorMinNetWorth = 1_000_000e18; // $1M (for reference)
    uint256 public qibMinSecurities = 100_000_000e18; // $100M securities owned

    // Events
    event EntityVerified(
        address indexed entity,
        KYCLevel kycLevel,
        string jurisdiction,
        address indexed verifiedBy
    );
    event ComplianceStatusChanged(
        address indexed entity,
        ComplianceStatus oldStatus,
        ComplianceStatus newStatus
    );
    event AccreditedInvestorStatusGranted(address indexed entity);
    event QIBStatusGranted(address indexed entity);
    event EntityWhitelisted(address indexed entity);
    event EntityBlacklisted(address indexed entity, string reason);
    event ViolationReported(
        address indexed entity,
        string violationType,
        address indexed reportedBy
    );
    event ViolationResolved(address indexed entity, uint256 violationIndex);

    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(COMPLIANCE_ADMIN_ROLE, admin);
        _grantRole(COMPLIANCE_OFFICER_ROLE, admin);
    }

    // ========== ENTITY VERIFICATION ==========

    /**
     * @notice Verify entity with KYC level and jurisdiction
     * @param entity Entity address
     * @param kycLevel KYC verification level
     * @param jurisdiction ISO 3166-1 alpha-2 code (US, GB, JP, etc.)
     * @param kycProvider KYC provider name
     * @param kycHash Hash of off-chain KYC documents
     */
    function verifyEntity(
        address entity,
        KYCLevel kycLevel,
        string memory jurisdiction,
        string memory kycProvider,
        bytes32 kycHash
    ) external onlyRole(KYC_PROVIDER_ROLE) {
        require(entity != address(0), "Invalid entity");
        require(kycLevel != KYCLevel.NONE, "Must specify KYC level");

        uint256 expiresAt = block.timestamp + kycExpirationPeriod;

        entityProfiles[entity] = EntityProfile({
            entity: entity,
            kycLevel: kycLevel,
            status: ComplianceStatus.APPROVED,
            isAccreditedInvestor: false,
            isQIB: false,
            isInstitution: kycLevel == KYCLevel.INSTITUTIONAL,
            jurisdiction: jurisdiction,
            verifiedAt: block.timestamp,
            expiresAt: expiresAt,
            verifiedBy: msg.sender,
            kycProvider: kycProvider,
            kycHash: kycHash
        });

        verifiedEntities.push(entity);

        emit EntityVerified(entity, kycLevel, jurisdiction, msg.sender);
    }

    /**
     * @notice Update entity KYC level
     */
    function updateKYCLevel(
        address entity,
        KYCLevel newLevel
    ) external onlyRole(COMPLIANCE_OFFICER_ROLE) {
        require(entityProfiles[entity].verifiedAt != 0, "Entity not verified");
        
        entityProfiles[entity].kycLevel = newLevel;
        entityProfiles[entity].isInstitution = newLevel == KYCLevel.INSTITUTIONAL;
        entityProfiles[entity].verifiedAt = block.timestamp;
        entityProfiles[entity].expiresAt = block.timestamp + kycExpirationPeriod;
    }

    /**
     * @notice Renew entity KYC verification
     */
    function renewKYC(
        address entity,
        bytes32 kycHash
    ) external onlyRole(KYC_PROVIDER_ROLE) {
        require(entityProfiles[entity].verifiedAt != 0, "Entity not verified");
        
        entityProfiles[entity].verifiedAt = block.timestamp;
        entityProfiles[entity].expiresAt = block.timestamp + kycExpirationPeriod;
        entityProfiles[entity].kycHash = kycHash;
        
        if (entityProfiles[entity].status == ComplianceStatus.EXPIRED) {
            entityProfiles[entity].status = ComplianceStatus.APPROVED;
        }
    }

    // ========== ACCREDITED INVESTOR / QIB DESIGNATION ==========

    /**
     * @notice Grant accredited investor status (Reg D 506(c))
     * @dev Requires income verification ($200K individual, $300K joint) or net worth verification ($1M+)
     */
    function grantAccreditedInvestorStatus(
        address entity
    ) external onlyRole(COMPLIANCE_OFFICER_ROLE) {
        require(entityProfiles[entity].verifiedAt != 0, "Entity not verified");
        require(entityProfiles[entity].kycLevel >= KYCLevel.ENHANCED, "Requires enhanced KYC");
        
        entityProfiles[entity].isAccreditedInvestor = true;
        
        emit AccreditedInvestorStatusGranted(entity);
    }

    /**
     * @notice Revoke accredited investor status
     */
    function revokeAccreditedInvestorStatus(
        address entity
    ) external onlyRole(COMPLIANCE_OFFICER_ROLE) {
        entityProfiles[entity].isAccreditedInvestor = false;
    }

    /**
     * @notice Grant QIB status (Rule 144A)
     * @dev Requires $100M+ in securities owned and managed
     */
    function grantQIBStatus(
        address entity
    ) external onlyRole(COMPLIANCE_OFFICER_ROLE) {
        require(entityProfiles[entity].verifiedAt != 0, "Entity not verified");
        require(entityProfiles[entity].kycLevel == KYCLevel.INSTITUTIONAL, "Requires institutional KYC");
        
        entityProfiles[entity].isQIB = true;
        
        emit QIBStatusGranted(entity);
    }

    /**
     * @notice Revoke QIB status
     */
    function revokeQIBStatus(
        address entity
    ) external onlyRole(COMPLIANCE_OFFICER_ROLE) {
        entityProfiles[entity].isQIB = false;
    }

    // ========== COMPLIANCE STATUS MANAGEMENT ==========

    /**
     * @notice Update entity compliance status
     */
    function setComplianceStatus(
        address entity,
        ComplianceStatus newStatus
    ) external onlyRole(COMPLIANCE_OFFICER_ROLE) {
        require(entityProfiles[entity].verifiedAt != 0, "Entity not verified");
        
        ComplianceStatus oldStatus = entityProfiles[entity].status;
        entityProfiles[entity].status = newStatus;
        
        emit ComplianceStatusChanged(entity, oldStatus, newStatus);
    }

    /**
     * @notice Check if entity KYC is expired
     */
    function checkKYCExpiration(address entity) external {
        EntityProfile storage profile = entityProfiles[entity];
        
        if (profile.verifiedAt != 0 && 
            block.timestamp > profile.expiresAt && 
            profile.status == ComplianceStatus.APPROVED) {
            profile.status = ComplianceStatus.EXPIRED;
            emit ComplianceStatusChanged(entity, ComplianceStatus.APPROVED, ComplianceStatus.EXPIRED);
        }
    }

    // ========== WHITELIST / BLACKLIST MANAGEMENT ==========

    /**
     * @notice Add entity to global whitelist (pre-approved institutions)
     */
    function addToWhitelist(address entity) external onlyRole(COMPLIANCE_ADMIN_ROLE) {
        require(entityProfiles[entity].verifiedAt != 0, "Entity not verified");
        require(!globalBlacklist[entity], "Entity is blacklisted");
        
        globalWhitelist[entity] = true;
        
        emit EntityWhitelisted(entity);
    }

    /**
     * @notice Remove entity from global whitelist
     */
    function removeFromWhitelist(address entity) external onlyRole(COMPLIANCE_ADMIN_ROLE) {
        globalWhitelist[entity] = false;
    }

    /**
     * @notice Add entity to global blacklist (sanctions, fraud)
     * @param reason Reason for blacklisting (e.g., "OFAC_SANCTIONS", "FRAUD_CONVICTION")
     */
    function addToBlacklist(
        address entity,
        string memory reason
    ) external onlyRole(COMPLIANCE_ADMIN_ROLE) {
        globalBlacklist[entity] = true;
        globalWhitelist[entity] = false; // Remove from whitelist if present
        
        // Revoke compliance status
        if (entityProfiles[entity].verifiedAt != 0) {
            entityProfiles[entity].status = ComplianceStatus.REVOKED;
        }
        
        blacklistedEntities.push(entity);
        
        emit EntityBlacklisted(entity, reason);
    }

    /**
     * @notice Remove entity from global blacklist
     */
    function removeFromBlacklist(address entity) external onlyRole(COMPLIANCE_ADMIN_ROLE) {
        globalBlacklist[entity] = false;
        
        // Restore compliance status if verified
        if (entityProfiles[entity].verifiedAt != 0) {
            entityProfiles[entity].status = ComplianceStatus.APPROVED;
        }
    }

    // ========== VIOLATION TRACKING ==========

    /**
     * @notice Report compliance violation
     * @param entity Entity address
     * @param violationType Type of violation
     * @param description Detailed description
     */
    function reportViolation(
        address entity,
        string memory violationType,
        string memory description
    ) external onlyRole(COMPLIANCE_OFFICER_ROLE) {
        ComplianceViolation memory violation = ComplianceViolation({
            entity: entity,
            violationType: violationType,
            description: description,
            reportedAt: block.timestamp,
            reportedBy: msg.sender,
            resolved: false
        });
        
        entityViolations[entity].push(violation);
        
        // Auto-suspend entity with violations
        if (entityProfiles[entity].verifiedAt != 0 && 
            entityProfiles[entity].status == ComplianceStatus.APPROVED) {
            entityProfiles[entity].status = ComplianceStatus.SUSPENDED;
            emit ComplianceStatusChanged(entity, ComplianceStatus.APPROVED, ComplianceStatus.SUSPENDED);
        }
        
        emit ViolationReported(entity, violationType, msg.sender);
    }

    /**
     * @notice Resolve compliance violation
     */
    function resolveViolation(
        address entity,
        uint256 violationIndex
    ) external onlyRole(COMPLIANCE_OFFICER_ROLE) {
        require(violationIndex < entityViolations[entity].length, "Invalid violation index");
        
        entityViolations[entity][violationIndex].resolved = true;
        
        emit ViolationResolved(entity, violationIndex);
    }

    // ========== COMPLIANCE CHECKS ==========

    /**
     * @notice Check if entity is compliant for transaction
     * @return compliant True if entity passes all compliance checks
     * @return reason Failure reason if not compliant
     */
    function isCompliant(address entity) external view returns (bool compliant, string memory reason) {
        // Check blacklist
        if (globalBlacklist[entity]) {
            return (false, "Entity is blacklisted");
        }

        EntityProfile memory profile = entityProfiles[entity];

        // Check if verified
        if (profile.verifiedAt == 0) {
            return (false, "Entity not verified");
        }

        // Check compliance status
        if (profile.status != ComplianceStatus.APPROVED) {
            if (profile.status == ComplianceStatus.PENDING) {
                return (false, "Verification pending");
            } else if (profile.status == ComplianceStatus.SUSPENDED) {
                return (false, "Compliance suspended");
            } else if (profile.status == ComplianceStatus.REVOKED) {
                return (false, "Compliance revoked");
            } else if (profile.status == ComplianceStatus.EXPIRED) {
                return (false, "KYC expired");
            }
        }

        // Check expiration
        if (block.timestamp > profile.expiresAt) {
            return (false, "KYC expired");
        }

        return (true, "");
    }

    /**
     * @notice Check if entity meets minimum KYC level
     */
    function meetsKYCLevel(
        address entity,
        KYCLevel requiredLevel
    ) external view returns (bool) {
        EntityProfile memory profile = entityProfiles[entity];
        return profile.kycLevel >= requiredLevel;
    }

    // ========== ADMIN FUNCTIONS ==========

    /**
     * @notice Update KYC expiration period
     */
    function setKYCExpirationPeriod(uint256 period) external onlyRole(COMPLIANCE_ADMIN_ROLE) {
        require(period >= 30 days && period <= 730 days, "Period must be 30-730 days");
        kycExpirationPeriod = period;
    }

    // ========== VIEW FUNCTIONS ==========

    function getEntityProfile(address entity) external view returns (EntityProfile memory) {
        return entityProfiles[entity];
    }

    function getEntityViolations(address entity) external view returns (ComplianceViolation[] memory) {
        return entityViolations[entity];
    }

    function getVerifiedEntities() external view returns (address[] memory) {
        return verifiedEntities;
    }

    function getBlacklistedEntities() external view returns (address[] memory) {
        return blacklistedEntities;
    }

    function isWhitelisted(address entity) external view returns (bool) {
        return globalWhitelist[entity];
    }

    function isBlacklisted(address entity) external view returns (bool) {
        return globalBlacklist[entity];
    }
}
