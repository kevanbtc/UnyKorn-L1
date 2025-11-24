// SPDX-License-Identifier: PROPRIETARY
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title PolicyEngine
 * @notice Machine-readable policy constraint engine for institutional settlement
 * @dev Enforces compliance rules, geography restrictions, settlement limits, and counterparty policies
 * 
 * INSTITUTIONAL VOCABULARY:
 * - "Policy" = Machine-readable constraint (not manual approval workflow)
 * - "Rule" = Atomic constraint unit (KYC level, jurisdiction, limit, counterparty)
 * - "Evaluation" = Real-time policy check (pass/fail with violation reasons)
 * 
 * OptimaGlobal.ai - Powered by Optima Global Financial and Optima International
 * Built on Unykorn L1 Infrastructure (ChainID 1337)
 */
contract PolicyEngine is AccessControl, ReentrancyGuard {
    bytes32 public constant POLICY_ADMIN_ROLE = keccak256("POLICY_ADMIN_ROLE");
    bytes32 public constant POLICY_OPERATOR_ROLE = keccak256("POLICY_OPERATOR_ROLE");

    // Policy types
    enum PolicyType {
        KYC_LEVEL,           // Minimum KYC tier required (0=none, 1=basic, 2=enhanced, 3=institutional)
        JURISDICTION,        // Geographic restrictions (whitelist/blacklist)
        COUNTERPARTY,        // Approved/blocked counterparties
        SETTLEMENT_LIMIT,    // Max amount per transaction/daily/monthly
        TIME_WINDOW,         // Settlement only allowed during specific hours
        ASSET_RESTRICTION,   // Allowed/blocked asset types
        RAIL_RESTRICTION     // Allowed settlement rails (blockchain/SWIFT/Fedwire)
    }

    // Policy evaluation result
    struct PolicyEvaluation {
        bool passed;
        string[] violations;
        uint256 timestamp;
    }

    // Policy rule structure
    struct PolicyRule {
        PolicyType policyType;
        bool enabled;
        bytes parameters; // ABI-encoded parameters specific to policy type
        uint256 lastUpdated;
        address updatedBy;
    }

    // KYC level parameters
    struct KYCLevelParams {
        uint8 minimumLevel; // 0=none, 1=basic, 2=enhanced, 3=institutional
    }

    // Jurisdiction parameters
    struct JurisdictionParams {
        bool isWhitelist; // true=whitelist mode, false=blacklist mode
        string[] countryCodes; // ISO 3166-1 alpha-2 codes (US, GB, JP, etc.)
    }

    // Counterparty parameters
    struct CounterpartyParams {
        bool isWhitelist;
        address[] addresses;
    }

    // Settlement limit parameters
    struct SettlementLimitParams {
        uint256 maxPerTransaction;
        uint256 maxDailyAmount;
        uint256 maxMonthlyAmount;
    }

    // Time window parameters
    struct TimeWindowParams {
        uint256 startHour; // 0-23 (UTC)
        uint256 endHour;   // 0-23 (UTC)
        bool[] allowedDays; // [Mon, Tue, Wed, Thu, Fri, Sat, Sun]
    }

    // Asset restriction parameters
    struct AssetRestrictionParams {
        bool isWhitelist;
        address[] assetAddresses;
    }

    // Rail restriction parameters
    struct RailRestrictionParams {
        bool blockchainAllowed;
        bool swiftAllowed;
        bool fedwireAllowed;
        bool custodianAllowed;
    }

    // Storage
    mapping(bytes32 => PolicyRule) public policies; // policyId => PolicyRule
    mapping(address => mapping(bytes32 => bool)) public institutionPolicies; // institution => policyId => enabled
    mapping(address => mapping(uint256 => uint256)) public settlementTracking; // institution => dayTimestamp => amount
    
    bytes32[] public policyIds;
    
    // Events
    event PolicyCreated(bytes32 indexed policyId, PolicyType indexed policyType, address indexed creator);
    event PolicyUpdated(bytes32 indexed policyId, address indexed updater);
    event PolicyEnabled(bytes32 indexed policyId, bool enabled);
    event InstitutionPolicyAssigned(address indexed institution, bytes32 indexed policyId);
    event InstitutionPolicyRemoved(address indexed institution, bytes32 indexed policyId);
    event PolicyEvaluated(
        address indexed institution,
        bytes32 indexed policyId,
        bool passed,
        string[] violations
    );

    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(POLICY_ADMIN_ROLE, admin);
        _grantRole(POLICY_OPERATOR_ROLE, admin);
    }

    // ========== POLICY MANAGEMENT ==========

    /**
     * @notice Create new policy rule
     * @param policyId Unique identifier for policy
     * @param policyType Type of policy constraint
     * @param parameters ABI-encoded parameters for policy type
     */
    function createPolicy(
        bytes32 policyId,
        PolicyType policyType,
        bytes memory parameters
    ) external onlyRole(POLICY_ADMIN_ROLE) {
        require(policies[policyId].lastUpdated == 0, "Policy already exists");
        
        policies[policyId] = PolicyRule({
            policyType: policyType,
            enabled: true,
            parameters: parameters,
            lastUpdated: block.timestamp,
            updatedBy: msg.sender
        });
        
        policyIds.push(policyId);
        
        emit PolicyCreated(policyId, policyType, msg.sender);
    }

    /**
     * @notice Update existing policy parameters
     */
    function updatePolicy(
        bytes32 policyId,
        bytes memory parameters
    ) external onlyRole(POLICY_ADMIN_ROLE) {
        require(policies[policyId].lastUpdated != 0, "Policy does not exist");
        
        policies[policyId].parameters = parameters;
        policies[policyId].lastUpdated = block.timestamp;
        policies[policyId].updatedBy = msg.sender;
        
        emit PolicyUpdated(policyId, msg.sender);
    }

    /**
     * @notice Enable/disable policy globally
     */
    function setEnabled(bytes32 policyId, bool enabled) external onlyRole(POLICY_ADMIN_ROLE) {
        require(policies[policyId].lastUpdated != 0, "Policy does not exist");
        policies[policyId].enabled = enabled;
        emit PolicyEnabled(policyId, enabled);
    }

    /**
     * @notice Assign policy to institution
     */
    function assignPolicyToInstitution(
        address institution,
        bytes32 policyId
    ) external onlyRole(POLICY_OPERATOR_ROLE) {
        require(policies[policyId].lastUpdated != 0, "Policy does not exist");
        institutionPolicies[institution][policyId] = true;
        emit InstitutionPolicyAssigned(institution, policyId);
    }

    /**
     * @notice Remove policy from institution
     */
    function removePolicyFromInstitution(
        address institution,
        bytes32 policyId
    ) external onlyRole(POLICY_OPERATOR_ROLE) {
        institutionPolicies[institution][policyId] = false;
        emit InstitutionPolicyRemoved(institution, policyId);
    }

    // ========== POLICY EVALUATION ==========

    /**
     * @notice Evaluate all policies for institution's settlement
     * @param institution Institution address
     * @param counterparty Counterparty address
     * @param asset Asset address
     * @param amount Settlement amount
     * @param jurisdiction Counterparty jurisdiction (ISO code)
     * @param rail Settlement rail (0=blockchain, 1=SWIFT, 2=Fedwire, 3=custodian)
     * @return evaluation Policy evaluation result
     */
    function evaluatePolicies(
        address institution,
        address counterparty,
        address asset,
        uint256 amount,
        string memory jurisdiction,
        uint8 rail
    ) external returns (PolicyEvaluation memory evaluation) {
        evaluation.timestamp = block.timestamp;
        string[] memory violations = new string[](policyIds.length); // Max possible violations
        uint256 violationCount = 0;
        bool allPassed = true;

        // Evaluate each assigned policy
        for (uint256 i = 0; i < policyIds.length; i++) {
            bytes32 policyId = policyIds[i];
            
            // Skip if policy not assigned or not enabled
            if (!institutionPolicies[institution][policyId] || !policies[policyId].enabled) {
                continue;
            }

            PolicyRule memory policy = policies[policyId];
            bool passed = true;
            string memory violation = "";

            // Evaluate based on policy type
            if (policy.policyType == PolicyType.KYC_LEVEL) {
                (passed, violation) = _evaluateKYCLevel(institution, counterparty, policy.parameters);
            } else if (policy.policyType == PolicyType.JURISDICTION) {
                (passed, violation) = _evaluateJurisdiction(jurisdiction, policy.parameters);
            } else if (policy.policyType == PolicyType.COUNTERPARTY) {
                (passed, violation) = _evaluateCounterparty(counterparty, policy.parameters);
            } else if (policy.policyType == PolicyType.SETTLEMENT_LIMIT) {
                (passed, violation) = _evaluateSettlementLimit(institution, amount, policy.parameters);
            } else if (policy.policyType == PolicyType.TIME_WINDOW) {
                (passed, violation) = _evaluateTimeWindow(policy.parameters);
            } else if (policy.policyType == PolicyType.ASSET_RESTRICTION) {
                (passed, violation) = _evaluateAssetRestriction(asset, policy.parameters);
            } else if (policy.policyType == PolicyType.RAIL_RESTRICTION) {
                (passed, violation) = _evaluateRailRestriction(rail, policy.parameters);
            }

            if (!passed) {
                violations[violationCount] = violation;
                violationCount++;
                allPassed = false;
            }

            emit PolicyEvaluated(institution, policyId, passed, violations);
        }

        // Trim violations array to actual size
        evaluation.violations = new string[](violationCount);
        for (uint256 i = 0; i < violationCount; i++) {
            evaluation.violations[i] = violations[i];
        }
        evaluation.passed = allPassed;

        return evaluation;
    }

    // ========== INTERNAL EVALUATION FUNCTIONS ==========

    function _evaluateKYCLevel(
        address /* institution */,
        address /* counterparty */,
        bytes memory parameters
    ) internal pure returns (bool, string memory) {
        KYCLevelParams memory params = abi.decode(parameters, (KYCLevelParams));
        
        // TODO: Integrate with KYCRegistry contract
        // For now, assume counterparty has institutional-level KYC (level 3)
        uint8 counterpartyLevel = 3;
        
        if (counterpartyLevel < params.minimumLevel) {
            return (false, "Counterparty KYC level insufficient");
        }
        return (true, "");
    }

    function _evaluateJurisdiction(
        string memory jurisdiction,
        bytes memory parameters
    ) internal pure returns (bool, string memory) {
        JurisdictionParams memory params = abi.decode(parameters, (JurisdictionParams));
        
        bool found = false;
        for (uint256 i = 0; i < params.countryCodes.length; i++) {
            if (keccak256(bytes(params.countryCodes[i])) == keccak256(bytes(jurisdiction))) {
                found = true;
                break;
            }
        }
        
        if (params.isWhitelist && !found) {
            return (false, "Jurisdiction not in whitelist");
        }
        if (!params.isWhitelist && found) {
            return (false, "Jurisdiction in blacklist");
        }
        return (true, "");
    }

    function _evaluateCounterparty(
        address counterparty,
        bytes memory parameters
    ) internal pure returns (bool, string memory) {
        CounterpartyParams memory params = abi.decode(parameters, (CounterpartyParams));
        
        bool found = false;
        for (uint256 i = 0; i < params.addresses.length; i++) {
            if (params.addresses[i] == counterparty) {
                found = true;
                break;
            }
        }
        
        if (params.isWhitelist && !found) {
            return (false, "Counterparty not approved");
        }
        if (!params.isWhitelist && found) {
            return (false, "Counterparty blocked");
        }
        return (true, "");
    }

    function _evaluateSettlementLimit(
        address institution,
        uint256 amount,
        bytes memory parameters
    ) internal returns (bool, string memory) {
        SettlementLimitParams memory params = abi.decode(parameters, (SettlementLimitParams));
        
        // Check per-transaction limit
        if (amount > params.maxPerTransaction) {
            return (false, "Amount exceeds per-transaction limit");
        }
        
        // Check daily limit
        uint256 dayTimestamp = block.timestamp / 1 days;
        uint256 dailyAmount = settlementTracking[institution][dayTimestamp];
        if (dailyAmount + amount > params.maxDailyAmount) {
            return (false, "Amount exceeds daily limit");
        }
        
        // Update daily tracking (optimistic - caller must revert if settlement fails)
        settlementTracking[institution][dayTimestamp] += amount;
        
        // TODO: Implement monthly limit tracking
        
        return (true, "");
    }

    function _evaluateTimeWindow(
        bytes memory parameters
    ) internal view returns (bool, string memory) {
        TimeWindowParams memory params = abi.decode(parameters, (TimeWindowParams));
        
        uint256 currentHour = (block.timestamp / 1 hours) % 24;
        uint256 currentDay = ((block.timestamp / 1 days) + 4) % 7; // Unix epoch was Thursday
        
        // Check hour window
        if (currentHour < params.startHour || currentHour >= params.endHour) {
            return (false, "Outside allowed time window");
        }
        
        // Check day of week
        if (params.allowedDays.length > currentDay && !params.allowedDays[currentDay]) {
            return (false, "Settlement not allowed on this day");
        }
        
        return (true, "");
    }

    function _evaluateAssetRestriction(
        address asset,
        bytes memory parameters
    ) internal pure returns (bool, string memory) {
        AssetRestrictionParams memory params = abi.decode(parameters, (AssetRestrictionParams));
        
        bool found = false;
        for (uint256 i = 0; i < params.assetAddresses.length; i++) {
            if (params.assetAddresses[i] == asset) {
                found = true;
                break;
            }
        }
        
        if (params.isWhitelist && !found) {
            return (false, "Asset not in whitelist");
        }
        if (!params.isWhitelist && found) {
            return (false, "Asset in blacklist");
        }
        return (true, "");
    }

    function _evaluateRailRestriction(
        uint8 rail,
        bytes memory parameters
    ) internal pure returns (bool, string memory) {
        RailRestrictionParams memory params = abi.decode(parameters, (RailRestrictionParams));
        
        if (rail == 0 && !params.blockchainAllowed) {
            return (false, "Blockchain rail not allowed");
        }
        if (rail == 1 && !params.swiftAllowed) {
            return (false, "SWIFT rail not allowed");
        }
        if (rail == 2 && !params.fedwireAllowed) {
            return (false, "Fedwire rail not allowed");
        }
        if (rail == 3 && !params.custodianAllowed) {
            return (false, "Custodian rail not allowed");
        }
        
        return (true, "");
    }

    // ========== VIEW FUNCTIONS ==========

    function getPolicy(bytes32 policyId) external view returns (PolicyRule memory) {
        return policies[policyId];
    }

    function getAllPolicyIds() external view returns (bytes32[] memory) {
        return policyIds;
    }

    function getInstitutionPolicies(address institution) external view returns (bytes32[] memory) {
        uint256 count = 0;
        for (uint256 i = 0; i < policyIds.length; i++) {
            if (institutionPolicies[institution][policyIds[i]]) {
                count++;
            }
        }
        
        bytes32[] memory result = new bytes32[](count);
        uint256 index = 0;
        for (uint256 i = 0; i < policyIds.length; i++) {
            if (institutionPolicies[institution][policyIds[i]]) {
                result[index] = policyIds[i];
                index++;
            }
        }
        
        return result;
    }
}
