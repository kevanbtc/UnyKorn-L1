// SPDX-License-Identifier: PROPRIETARY
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title KYCRegistry
 * @notice Dedicated KYC verification and document registry
 * @dev Stores KYC verification records with document hashes and provider attestations
 * 
 * INSTITUTIONAL VOCABULARY:
 * - "KYC" = Know Your Customer (identity verification)
 * - "AML" = Anti-Money Laundering (transaction monitoring)
 * - "CIP" = Customer Identification Program (initial verification)
 * - "EDD" = Enhanced Due Diligence (high-risk customers)
 * - "PEP" = Politically Exposed Person (requires enhanced monitoring)
 * 
 * OptimaGlobal.ai - Powered by Optima Global Financial and Optima International
 * Built on Unykorn L1 Infrastructure (ChainID 1337)
 */
contract KYCRegistry is AccessControl {
    bytes32 public constant KYC_ADMIN_ROLE = keccak256("KYC_ADMIN_ROLE");
    bytes32 public constant KYC_PROVIDER_ROLE = keccak256("KYC_PROVIDER_ROLE");

    // KYC document types
    enum DocumentType {
        PASSPORT,
        DRIVERS_LICENSE,
        NATIONAL_ID,
        PROOF_OF_ADDRESS,
        CORPORATE_REGISTRY,
        TAX_ID,
        BANK_STATEMENT,
        FINANCIAL_STATEMENT
    }

    // Risk rating
    enum RiskRating {
        LOW,
        MEDIUM,
        HIGH,
        PROHIBITED
    }

    // KYC record
    struct KYCRecord {
        address entity;
        bool verified;
        uint256 verifiedAt;
        uint256 expiresAt;
        address verifiedBy;
        string providerName;        // "Chainalysis", "Sumsub", "Onfido", etc.
        bytes32 providerRecordId;   // External provider's record ID
        RiskRating riskRating;
        bool isPEP;                 // Politically Exposed Person
        bool requiresEDD;           // Enhanced Due Diligence required
        string countryOfResidence;
        string nationality;
    }

    // Document verification
    struct DocumentVerification {
        DocumentType docType;
        bytes32 documentHash;       // Hash of encrypted document
        bool verified;
        uint256 verifiedAt;
        address verifiedBy;
        uint256 expiresAt;
    }

    // Address verification (proof of address)
    struct AddressVerification {
        string addressLine1;
        string addressLine2;
        string city;
        string stateProvince;
        string postalCode;
        string country;             // ISO 3166-1 alpha-2
        bytes32 proofHash;          // Hash of proof of address document
        bool verified;
        uint256 verifiedAt;
    }

    // Corporate entity info (for institutional accounts)
    struct CorporateInfo {
        string legalName;
        string registrationNumber;
        string registrationCountry;
        string businessType;        // "BANK", "FUND", "BROKER_DEALER", etc.
        address[] authorizedSigners;
        bool verified;
        uint256 verifiedAt;
    }

    // Storage
    mapping(address => KYCRecord) public kycRecords;
    mapping(address => DocumentVerification[]) public entityDocuments;
    mapping(address => AddressVerification) public addressVerifications;
    mapping(address => CorporateInfo) public corporateInfo;
    mapping(address => bool) public pepList; // PEP registry
    
    address[] public verifiedEntities;
    address[] public highRiskEntities;

    // KYC provider registry
    mapping(address => bool) public approvedProviders;
    mapping(string => address) public providerNameToAddress;

    // Configuration
    uint256 public individualKYCValidity = 365 days; // 1 year
    uint256 public corporateKYCValidity = 730 days;  // 2 years
    uint256 public documentValidity = 180 days;      // 6 months

    // Events
    event KYCVerified(
        address indexed entity,
        address indexed provider,
        RiskRating riskRating
    );
    event KYCRevoked(address indexed entity, string reason);
    event DocumentVerified(
        address indexed entity,
        DocumentType indexed docType,
        address indexed verifiedBy
    );
    event AddressVerified(address indexed entity, string country);
    event CorporateEntityVerified(address indexed entity, string legalName);
    event PEPStatusUpdated(address indexed entity, bool isPEP);
    event RiskRatingChanged(address indexed entity, RiskRating oldRating, RiskRating newRating);

    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(KYC_ADMIN_ROLE, admin);
    }

    // ========== KYC PROVIDER MANAGEMENT ==========

    /**
     * @notice Register approved KYC provider
     */
    function registerKYCProvider(
        address provider,
        string memory providerName
    ) external onlyRole(KYC_ADMIN_ROLE) {
        require(provider != address(0), "Invalid provider");
        
        approvedProviders[provider] = true;
        providerNameToAddress[providerName] = provider;
        _grantRole(KYC_PROVIDER_ROLE, provider);
    }

    /**
     * @notice Revoke KYC provider
     */
    function revokeKYCProvider(address provider) external onlyRole(KYC_ADMIN_ROLE) {
        approvedProviders[provider] = false;
        _revokeRole(KYC_PROVIDER_ROLE, provider);
    }

    // ========== KYC VERIFICATION ==========

    /**
     * @notice Verify individual KYC
     * @param entity Entity address
     * @param providerRecordId External provider's record ID
     * @param riskRating Risk assessment
     * @param _isPEP Politically Exposed Person status
     * @param countryOfResidence ISO 3166-1 alpha-2 code
     * @param nationality ISO 3166-1 alpha-2 code
     */
    function verifyIndividualKYC(
        address entity,
        bytes32 providerRecordId,
        RiskRating riskRating,
        bool _isPEP,
        string memory countryOfResidence,
        string memory nationality
    ) external onlyRole(KYC_PROVIDER_ROLE) {
        require(entity != address(0), "Invalid entity");
        require(riskRating != RiskRating.PROHIBITED, "Cannot verify prohibited entity");

        uint256 expiresAt = block.timestamp + individualKYCValidity;

        kycRecords[entity] = KYCRecord({
            entity: entity,
            verified: true,
            verifiedAt: block.timestamp,
            expiresAt: expiresAt,
            verifiedBy: msg.sender,
            providerName: _getProviderName(msg.sender),
            providerRecordId: providerRecordId,
            riskRating: riskRating,
            isPEP: _isPEP,
            requiresEDD: _isPEP || riskRating == RiskRating.HIGH,
            countryOfResidence: countryOfResidence,
            nationality: nationality
        });

        verifiedEntities.push(entity);

        if (_isPEP) {
            pepList[entity] = true;
            emit PEPStatusUpdated(entity, true);
        }

        if (riskRating == RiskRating.HIGH) {
            highRiskEntities.push(entity);
        }

        emit KYCVerified(entity, msg.sender, riskRating);
    }

    /**
     * @notice Verify corporate entity KYC
     */
    function verifyCorporateKYC(
        address entity,
        bytes32 providerRecordId,
        RiskRating riskRating,
        string memory legalName,
        string memory registrationNumber,
        string memory registrationCountry,
        string memory businessType
    ) external onlyRole(KYC_PROVIDER_ROLE) {
        require(entity != address(0), "Invalid entity");

        uint256 expiresAt = block.timestamp + corporateKYCValidity;

        kycRecords[entity] = KYCRecord({
            entity: entity,
            verified: true,
            verifiedAt: block.timestamp,
            expiresAt: expiresAt,
            verifiedBy: msg.sender,
            providerName: _getProviderName(msg.sender),
            providerRecordId: providerRecordId,
            riskRating: riskRating,
            isPEP: false,
            requiresEDD: riskRating == RiskRating.HIGH,
            countryOfResidence: registrationCountry,
            nationality: registrationCountry
        });

        corporateInfo[entity] = CorporateInfo({
            legalName: legalName,
            registrationNumber: registrationNumber,
            registrationCountry: registrationCountry,
            businessType: businessType,
            authorizedSigners: new address[](0),
            verified: true,
            verifiedAt: block.timestamp
        });

        verifiedEntities.push(entity);

        if (riskRating == RiskRating.HIGH) {
            highRiskEntities.push(entity);
        }

        emit KYCVerified(entity, msg.sender, riskRating);
        emit CorporateEntityVerified(entity, legalName);
    }

    /**
     * @notice Renew KYC verification
     */
    function renewKYC(
        address entity,
        bytes32 newProviderRecordId
    ) external onlyRole(KYC_PROVIDER_ROLE) {
        require(kycRecords[entity].verified, "Entity not verified");

        bool isCorporate = corporateInfo[entity].verified;
        uint256 validityPeriod = isCorporate ? corporateKYCValidity : individualKYCValidity;

        kycRecords[entity].verifiedAt = block.timestamp;
        kycRecords[entity].expiresAt = block.timestamp + validityPeriod;
        kycRecords[entity].providerRecordId = newProviderRecordId;
        kycRecords[entity].verifiedBy = msg.sender;
    }

    /**
     * @notice Revoke KYC verification
     */
    function revokeKYC(
        address entity,
        string memory reason
    ) external onlyRole(KYC_ADMIN_ROLE) {
        require(kycRecords[entity].verified, "Entity not verified");

        kycRecords[entity].verified = false;
        kycRecords[entity].riskRating = RiskRating.PROHIBITED;

        emit KYCRevoked(entity, reason);
    }

    // ========== DOCUMENT VERIFICATION ==========

    /**
     * @notice Verify KYC document
     * @param entity Entity address
     * @param docType Document type
     * @param documentHash Hash of encrypted document
     */
    function verifyDocument(
        address entity,
        DocumentType docType,
        bytes32 documentHash
    ) external onlyRole(KYC_PROVIDER_ROLE) {
        DocumentVerification memory doc = DocumentVerification({
            docType: docType,
            documentHash: documentHash,
            verified: true,
            verifiedAt: block.timestamp,
            verifiedBy: msg.sender,
            expiresAt: block.timestamp + documentValidity
        });

        entityDocuments[entity].push(doc);

        emit DocumentVerified(entity, docType, msg.sender);
    }

    /**
     * @notice Verify address
     */
    function verifyAddress(
        address entity,
        string memory addressLine1,
        string memory city,
        string memory stateProvince,
        string memory postalCode,
        string memory country,
        bytes32 proofHash
    ) external onlyRole(KYC_PROVIDER_ROLE) {
        addressVerifications[entity] = AddressVerification({
            addressLine1: addressLine1,
            addressLine2: "",
            city: city,
            stateProvince: stateProvince,
            postalCode: postalCode,
            country: country,
            proofHash: proofHash,
            verified: true,
            verifiedAt: block.timestamp
        });

        emit AddressVerified(entity, country);
    }

    // ========== CORPORATE ENTITY MANAGEMENT ==========

    /**
     * @notice Add authorized signer to corporate account
     */
    function addAuthorizedSigner(
        address corporateEntity,
        address signer
    ) external onlyRole(KYC_PROVIDER_ROLE) {
        require(corporateInfo[corporateEntity].verified, "Corporate entity not verified");
        require(signer != address(0), "Invalid signer");

        corporateInfo[corporateEntity].authorizedSigners.push(signer);
    }

    /**
     * @notice Check if address is authorized signer for corporate entity
     */
    function isAuthorizedSigner(
        address corporateEntity,
        address signer
    ) external view returns (bool) {
        address[] memory signers = corporateInfo[corporateEntity].authorizedSigners;
        for (uint256 i = 0; i < signers.length; i++) {
            if (signers[i] == signer) {
                return true;
            }
        }
        return false;
    }

    // ========== RISK MANAGEMENT ==========

    /**
     * @notice Update risk rating
     */
    function updateRiskRating(
        address entity,
        RiskRating newRating
    ) external onlyRole(KYC_ADMIN_ROLE) {
        require(kycRecords[entity].verified, "Entity not verified");

        RiskRating oldRating = kycRecords[entity].riskRating;
        kycRecords[entity].riskRating = newRating;
        kycRecords[entity].requiresEDD = newRating == RiskRating.HIGH || kycRecords[entity].isPEP;

        if (newRating == RiskRating.HIGH) {
            highRiskEntities.push(entity);
        }

        emit RiskRatingChanged(entity, oldRating, newRating);
    }

    /**
     * @notice Update PEP status
     */
    function updatePEPStatus(
        address entity,
        bool isPEP
    ) external onlyRole(KYC_ADMIN_ROLE) {
        require(kycRecords[entity].verified, "Entity not verified");

        kycRecords[entity].isPEP = isPEP;
        kycRecords[entity].requiresEDD = isPEP || kycRecords[entity].riskRating == RiskRating.HIGH;
        pepList[entity] = isPEP;

        emit PEPStatusUpdated(entity, isPEP);
    }

    // ========== KYC CHECKS ==========

    /**
     * @notice Check if entity has valid KYC
     */
    function hasValidKYC(address entity) external view returns (bool) {
        KYCRecord memory record = kycRecords[entity];
        return record.verified && 
               block.timestamp <= record.expiresAt &&
               record.riskRating != RiskRating.PROHIBITED;
    }

    /**
     * @notice Check if entity requires Enhanced Due Diligence
     */
    function requiresEnhancedDueDiligence(address entity) external view returns (bool) {
        return kycRecords[entity].requiresEDD;
    }

    /**
     * @notice Get entity risk rating
     */
    function getRiskRating(address entity) external view returns (RiskRating) {
        return kycRecords[entity].riskRating;
    }

    // ========== ADMIN FUNCTIONS ==========

    /**
     * @notice Update KYC validity periods
     */
    function setKYCValidityPeriods(
        uint256 _individualValidity,
        uint256 _corporateValidity,
        uint256 _documentValidity
    ) external onlyRole(KYC_ADMIN_ROLE) {
        require(_individualValidity >= 30 days, "Individual validity too short");
        require(_corporateValidity >= 30 days, "Corporate validity too short");
        require(_documentValidity >= 30 days, "Document validity too short");

        individualKYCValidity = _individualValidity;
        corporateKYCValidity = _corporateValidity;
        documentValidity = _documentValidity;
    }

    // ========== VIEW FUNCTIONS ==========

    function getKYCRecord(address entity) external view returns (KYCRecord memory) {
        return kycRecords[entity];
    }

    function getEntityDocuments(address entity) external view returns (DocumentVerification[] memory) {
        return entityDocuments[entity];
    }

    function getAddressVerification(address entity) external view returns (AddressVerification memory) {
        return addressVerifications[entity];
    }

    function getCorporateInfo(address entity) external view returns (CorporateInfo memory) {
        return corporateInfo[entity];
    }

    function getVerifiedEntities() external view returns (address[] memory) {
        return verifiedEntities;
    }

    function getHighRiskEntities() external view returns (address[] memory) {
        return highRiskEntities;
    }

    function isPEP(address entity) external view returns (bool) {
        return pepList[entity];
    }

    // ========== INTERNAL HELPERS ==========

    function _getProviderName(address provider) internal view returns (string memory) {
        // Simple lookup - in production would use reverse mapping
        if (approvedProviders[provider]) {
            return "Approved Provider";
        }
        return "Unknown";
    }
}
