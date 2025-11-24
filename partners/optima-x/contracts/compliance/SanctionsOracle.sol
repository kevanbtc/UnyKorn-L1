// SPDX-License-Identifier: PROPRIETARY
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title SanctionsOracle
 * @notice Real-time sanctions screening against OFAC, UN, EU watchlists
 * @dev On-chain oracle for sanctions list checks with off-chain data feed integration
 * 
 * INSTITUTIONAL VOCABULARY:
 * - "Sanctions List" = Prohibited entities (OFAC SDN, UN Security Council, EU)
 * - "Screening" = Real-time check against watchlists (not historical lookup)
 * - "Hit" = Positive match on sanctions list (transaction must be blocked)
 * - "False Positive" = Match requiring manual review (name similarity)
 * - "OFAC" = Office of Foreign Assets Control (US Treasury)
 * - "SDN" = Specially Designated Nationals (OFAC list)
 * - "PEP" = Politically Exposed Person (enhanced monitoring, not blocked)
 * 
 * OptimaGlobal.ai - Powered by Optima Global Financial and Optima International
 * Built on Unykorn L1 Infrastructure (ChainID 1337)
 */
contract SanctionsOracle is AccessControl {
    bytes32 public constant ORACLE_ADMIN_ROLE = keccak256("ORACLE_ADMIN_ROLE");
    bytes32 public constant ORACLE_UPDATER_ROLE = keccak256("ORACLE_UPDATER_ROLE");
    bytes32 public constant SCREENER_ROLE = keccak256("SCREENER_ROLE");

    // Sanctions list types
    enum SanctionsList {
        OFAC_SDN,           // US OFAC Specially Designated Nationals
        OFAC_NONSDN,        // US OFAC Non-SDN lists (sectoral sanctions)
        UN_CONSOLIDATED,    // UN Security Council Consolidated List
        EU_CONSOLIDATED,    // EU Consolidated Financial Sanctions List
        UK_CONSOLIDATED,    // UK HM Treasury Consolidated List
        INTERPOL,           // INTERPOL Red Notices
        CUSTOM              // Custom institutional watchlist
    }

    // Screening result
    enum ScreeningResult {
        CLEAR,              // No match found
        HIT,                // Definitive match (block transaction)
        POTENTIAL_MATCH,    // Possible match (requires manual review)
        UNKNOWN             // Entity not screened yet
    }

    // Sanctions entry
    struct SanctionsEntry {
        address entity;
        SanctionsList listType;
        string externalId;          // SDN number, UN ID, etc.
        string name;                // Entity name (for reference)
        string program;             // Sanctions program (e.g., "RUSSIA", "IRAN", "TERRORISM")
        bool active;
        uint256 addedAt;
        uint256 updatedAt;
        address addedBy;
        string reason;              // Reason for sanctions
    }

    // Screening record
    struct ScreeningRecord {
        address entity;
        ScreeningResult result;
        SanctionsList[] matchedLists;
        uint256 screenedAt;
        address screenedBy;
        bool manualReviewRequired;
        bool manualReviewCompleted;
        string notes;
    }

    // Storage
    mapping(address => SanctionsEntry) public sanctionedEntities;
    mapping(address => ScreeningRecord) public screeningRecords;
    mapping(address => bool) public isSanctioned; // Quick lookup
    
    address[] public sanctionedAddresses;
    address[] public pendingReview;

    // Off-chain data feed integration
    mapping(address => bool) public trustedDataFeeds; // Chainalysis, Elliptic, etc.
    uint256 public lastOracleUpdate;
    bytes32 public latestDataHash; // Hash of latest sanctions list data

    // Configuration
    uint256 public screeningValidityPeriod = 7 days; // Screening valid for 7 days
    bool public autoBlockOnHit = true; // Automatically block sanctioned addresses
    bool public requireManualReviewForPotentialMatches = true;

    // Events
    event EntitySanctioned(
        address indexed entity,
        SanctionsList indexed listType,
        string program,
        address indexed addedBy
    );
    event EntityUnsanctioned(address indexed entity, string reason);
    event ScreeningPerformed(
        address indexed entity,
        ScreeningResult result,
        bool manualReviewRequired
    );
    event ManualReviewCompleted(
        address indexed entity,
        ScreeningResult finalResult,
        address indexed reviewer
    );
    event OracleUpdated(uint256 timestamp, bytes32 dataHash, address indexed updater);
    event DataFeedAdded(address indexed dataFeed, string providerName);

    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ORACLE_ADMIN_ROLE, admin);
        _grantRole(ORACLE_UPDATER_ROLE, admin);
        _grantRole(SCREENER_ROLE, admin);
    }

    // ========== SANCTIONS LIST MANAGEMENT ==========

    /**
     * @notice Add entity to sanctions list
     * @param entity Entity address
     * @param listType Sanctions list type
     * @param externalId External ID (SDN number, UN ID, etc.)
     * @param name Entity name
     * @param program Sanctions program (e.g., "RUSSIA", "IRAN")
     * @param reason Reason for sanctions
     */
    function addToSanctionsList(
        address entity,
        SanctionsList listType,
        string memory externalId,
        string memory name,
        string memory program,
        string memory reason
    ) external onlyRole(ORACLE_UPDATER_ROLE) {
        require(entity != address(0), "Invalid entity");

        sanctionedEntities[entity] = SanctionsEntry({
            entity: entity,
            listType: listType,
            externalId: externalId,
            name: name,
            program: program,
            active: true,
            addedAt: block.timestamp,
            updatedAt: block.timestamp,
            addedBy: msg.sender,
            reason: reason
        });

        isSanctioned[entity] = true;
        sanctionedAddresses.push(entity);

        emit EntitySanctioned(entity, listType, program, msg.sender);
    }

    /**
     * @notice Remove entity from sanctions list
     * @param entity Entity address
     * @param reason Reason for removal (e.g., "Sanctions lifted", "False positive")
     */
    function removeFromSanctionsList(
        address entity,
        string memory reason
    ) external onlyRole(ORACLE_ADMIN_ROLE) {
        require(isSanctioned[entity], "Entity not sanctioned");

        sanctionedEntities[entity].active = false;
        sanctionedEntities[entity].updatedAt = block.timestamp;
        isSanctioned[entity] = false;

        emit EntityUnsanctioned(entity, reason);
    }

    /**
     * @notice Bulk add entities to sanctions list
     * @param entities Array of entity addresses
     * @param listType Sanctions list type
     * @param program Sanctions program
     */
    function bulkAddToSanctionsList(
        address[] memory entities,
        SanctionsList listType,
        string memory program
    ) external onlyRole(ORACLE_UPDATER_ROLE) {
        for (uint256 i = 0; i < entities.length; i++) {
            if (entities[i] != address(0) && !isSanctioned[entities[i]]) {
                sanctionedEntities[entities[i]] = SanctionsEntry({
                    entity: entities[i],
                    listType: listType,
                    externalId: "",
                    name: "",
                    program: program,
                    active: true,
                    addedAt: block.timestamp,
                    updatedAt: block.timestamp,
                    addedBy: msg.sender,
                    reason: "Bulk import"
                });

                isSanctioned[entities[i]] = true;
                sanctionedAddresses.push(entities[i]);

                emit EntitySanctioned(entities[i], listType, program, msg.sender);
            }
        }
    }

    // ========== SANCTIONS SCREENING ==========

    /**
     * @notice Screen entity against sanctions lists
     * @param entity Entity address
     * @return result Screening result
     * @return manualReviewRequired Whether manual review is required
     */
    function screenEntity(
        address entity
    ) external onlyRole(SCREENER_ROLE) returns (ScreeningResult result, bool manualReviewRequired) {
        // Check if entity is on sanctions list
        if (isSanctioned[entity] && sanctionedEntities[entity].active) {
            result = ScreeningResult.HIT;
            manualReviewRequired = false;

            SanctionsList[] memory matchedLists = new SanctionsList[](1);
            matchedLists[0] = sanctionedEntities[entity].listType;

            screeningRecords[entity] = ScreeningRecord({
                entity: entity,
                result: result,
                matchedLists: matchedLists,
                screenedAt: block.timestamp,
                screenedBy: msg.sender,
                manualReviewRequired: false,
                manualReviewCompleted: false,
                notes: "Direct sanctions hit"
            });
        } else {
            // No direct match - could implement fuzzy matching here
            result = ScreeningResult.CLEAR;
            manualReviewRequired = false;

            screeningRecords[entity] = ScreeningRecord({
                entity: entity,
                result: result,
                matchedLists: new SanctionsList[](0),
                screenedAt: block.timestamp,
                screenedBy: msg.sender,
                manualReviewRequired: false,
                manualReviewCompleted: false,
                notes: "Clear - no matches"
            });
        }

        emit ScreeningPerformed(entity, result, manualReviewRequired);

        return (result, manualReviewRequired);
    }

    /**
     * @notice Quick sanctions check (view function)
     * @param entity Entity address
     * @return sanctioned Whether entity is sanctioned
     */
    function checkSanctions(address entity) external view returns (bool sanctioned) {
        return isSanctioned[entity] && sanctionedEntities[entity].active;
    }

    /**
     * @notice Check if screening is valid (not expired)
     */
    function hasValidScreening(address entity) external view returns (bool) {
        ScreeningRecord memory record = screeningRecords[entity];
        if (record.screenedAt == 0) return false;
        
        return block.timestamp <= record.screenedAt + screeningValidityPeriod;
    }

    /**
     * @notice Flag entity for manual review
     * @param entity Entity address
     * @param notes Review notes
     */
    function flagForManualReview(
        address entity,
        string memory notes
    ) external onlyRole(SCREENER_ROLE) {
        screeningRecords[entity].result = ScreeningResult.POTENTIAL_MATCH;
        screeningRecords[entity].manualReviewRequired = true;
        screeningRecords[entity].notes = notes;
        
        pendingReview.push(entity);
        
        emit ScreeningPerformed(entity, ScreeningResult.POTENTIAL_MATCH, true);
    }

    /**
     * @notice Complete manual review
     * @param entity Entity address
     * @param finalResult Final screening result after review
     * @param notes Review notes
     */
    function completeManualReview(
        address entity,
        ScreeningResult finalResult,
        string memory notes
    ) external onlyRole(ORACLE_ADMIN_ROLE) {
        require(screeningRecords[entity].manualReviewRequired, "No manual review required");
        
        screeningRecords[entity].result = finalResult;
        screeningRecords[entity].manualReviewCompleted = true;
        screeningRecords[entity].notes = notes;
        
        // If confirmed hit, add to sanctions list
        if (finalResult == ScreeningResult.HIT && !isSanctioned[entity]) {
            sanctionedEntities[entity] = SanctionsEntry({
                entity: entity,
                listType: SanctionsList.CUSTOM,
                externalId: "",
                name: "",
                program: "MANUAL_REVIEW",
                active: true,
                addedAt: block.timestamp,
                updatedAt: block.timestamp,
                addedBy: msg.sender,
                reason: "Confirmed via manual review"
            });
            
            isSanctioned[entity] = true;
            sanctionedAddresses.push(entity);
        }
        
        emit ManualReviewCompleted(entity, finalResult, msg.sender);
    }

    // ========== DATA FEED INTEGRATION ==========

    /**
     * @notice Register trusted data feed (Chainalysis, Elliptic, etc.)
     * @param dataFeed Data feed address
     * @param providerName Provider name
     */
    function registerDataFeed(
        address dataFeed,
        string memory providerName
    ) external onlyRole(ORACLE_ADMIN_ROLE) {
        require(dataFeed != address(0), "Invalid data feed");
        
        trustedDataFeeds[dataFeed] = true;
        _grantRole(ORACLE_UPDATER_ROLE, dataFeed);
        
        emit DataFeedAdded(dataFeed, providerName);
    }

    /**
     * @notice Revoke data feed
     */
    function revokeDataFeed(address dataFeed) external onlyRole(ORACLE_ADMIN_ROLE) {
        trustedDataFeeds[dataFeed] = false;
        _revokeRole(ORACLE_UPDATER_ROLE, dataFeed);
    }

    /**
     * @notice Update oracle with latest sanctions data
     * @param dataHash Hash of latest sanctions list data
     */
    function updateOracle(bytes32 dataHash) external onlyRole(ORACLE_UPDATER_ROLE) {
        lastOracleUpdate = block.timestamp;
        latestDataHash = dataHash;
        
        emit OracleUpdated(block.timestamp, dataHash, msg.sender);
    }

    // ========== ADMIN CONFIGURATION ==========

    /**
     * @notice Set screening validity period
     */
    function setScreeningValidityPeriod(uint256 period) external onlyRole(ORACLE_ADMIN_ROLE) {
        require(period >= 1 days && period <= 30 days, "Period must be 1-30 days");
        screeningValidityPeriod = period;
    }

    /**
     * @notice Set auto-block behavior
     */
    function setAutoBlockOnHit(bool enabled) external onlyRole(ORACLE_ADMIN_ROLE) {
        autoBlockOnHit = enabled;
    }

    /**
     * @notice Set manual review requirement
     */
    function setRequireManualReview(bool required) external onlyRole(ORACLE_ADMIN_ROLE) {
        requireManualReviewForPotentialMatches = required;
    }

    // ========== VIEW FUNCTIONS ==========

    function getSanctionsEntry(address entity) external view returns (SanctionsEntry memory) {
        return sanctionedEntities[entity];
    }

    function getScreeningRecord(address entity) external view returns (ScreeningRecord memory) {
        return screeningRecords[entity];
    }

    function getSanctionedAddresses() external view returns (address[] memory) {
        return sanctionedAddresses;
    }

    function getPendingReviewAddresses() external view returns (address[] memory) {
        return pendingReview;
    }

    function isTrustedDataFeed(address dataFeed) external view returns (bool) {
        return trustedDataFeeds[dataFeed];
    }

    /**
     * @notice Get screening statistics
     */
    function getScreeningStats() external view returns (
        uint256 totalSanctioned,
        uint256 totalScreened,
        uint256 pendingReviewCount,
        uint256 lastUpdateTimestamp
    ) {
        totalSanctioned = sanctionedAddresses.length;
        totalScreened = 0; // Would need separate counter in production
        pendingReviewCount = pendingReview.length;
        lastUpdateTimestamp = lastOracleUpdate;
    }

    // ========== TRANSACTION BLOCKING ==========

    /**
     * @notice Check if transaction should be blocked
     * @param from Sender address
     * @param to Receiver address
     * @return blocked Whether transaction should be blocked
     * @return reason Reason for blocking
     */
    function shouldBlockTransaction(
        address from,
        address to
    ) external view returns (bool blocked, string memory reason) {
        if (isSanctioned[from] && sanctionedEntities[from].active) {
            return (true, "Sender is sanctioned");
        }
        if (isSanctioned[to] && sanctionedEntities[to].active) {
            return (true, "Receiver is sanctioned");
        }
        
        // Check if screening is required
        if (screeningRecords[from].screenedAt == 0) {
            return (true, "Sender requires sanctions screening");
        }
        if (screeningRecords[to].screenedAt == 0) {
            return (true, "Receiver requires sanctions screening");
        }
        
        // Check if screening is expired
        if (block.timestamp > screeningRecords[from].screenedAt + screeningValidityPeriod) {
            return (true, "Sender screening expired");
        }
        if (block.timestamp > screeningRecords[to].screenedAt + screeningValidityPeriod) {
            return (true, "Receiver screening expired");
        }
        
        return (false, "");
    }
}
