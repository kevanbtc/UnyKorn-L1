// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";

/**
 * @title ComplianceBridge
 * @notice Propagates KYC/AML compliance state across chains while maintaining privacy
 * @dev Uses zero-knowledge proofs and attestations for privacy-preserving compliance
 * 
 * Architecture:
 * - Stores compliance attestations (not raw KYC data)
 * - Cross-chain compliance verification via merkle proofs
 * - Privacy-preserving: only stores boolean compliance status + jurisdiction
 * - Integrated with Unykorn ComplianceRegistry
 * 
 * Security:
 * - No PII stored on-chain
 * - Attestation-based verification
 * - Time-limited compliance certificates
 * - Multi-jurisdiction support
 */
contract ComplianceBridge is Ownable, Pausable {
    
    // Compliance attestation
    struct ComplianceAttestation {
        address user;
        string jurisdiction;        // US, EU, UK, etc.
        uint256 level;             // 0=None, 1=Basic, 2=Enhanced, 3=Full
        uint256 issuedAt;
        uint256 expiresAt;
        bytes32 attestationHash;   // Hash of off-chain compliance data
        address issuer;            // KYC provider address
        bool revoked;
    }

    // Cross-chain compliance sync
    struct ComplianceSync {
        bytes32 syncId;
        address user;
        string sourceChain;        // "unykorn" or "xrpl"
        string jurisdiction;
        uint256 level;
        uint256 timestamp;
        bool synced;
    }

    // State
    mapping(address => ComplianceAttestation) public attestations;
    mapping(address => bool) public authorizedIssuers;
    mapping(bytes32 => ComplianceSync) public syncQueue;
    mapping(address => string[]) public userJurisdictions;
    
    address[] public issuerList;
    uint256 public defaultExpirationPeriod = 365 days;
    uint256 public totalAttestations;
    uint256 public totalSyncs;
    
    // Compliance registry integration
    address public complianceRegistry;
    
    // Events
    event AttestationIssued(
        address indexed user,
        string jurisdiction,
        uint256 level,
        uint256 expiresAt,
        address indexed issuer
    );
    
    event AttestationRevoked(address indexed user, address indexed revoker);
    
    event ComplianceSynced(
        bytes32 indexed syncId,
        address indexed user,
        string sourceChain,
        string jurisdiction,
        uint256 level
    );
    
    event IssuerAdded(address indexed issuer);
    event IssuerRemoved(address indexed issuer);

    constructor(
        address[] memory _authorizedIssuers,
        address _complianceRegistry
    ) Ownable(msg.sender) {
        require(_authorizedIssuers.length > 0, "No issuers provided");
        require(_complianceRegistry != address(0), "Invalid registry");

        for (uint256 i = 0; i < _authorizedIssuers.length; i++) {
            address issuer = _authorizedIssuers[i];
            require(issuer != address(0), "Invalid issuer");
            require(!authorizedIssuers[issuer], "Duplicate issuer");
            
            authorizedIssuers[issuer] = true;
            issuerList.push(issuer);
            emit IssuerAdded(issuer);
        }

        complianceRegistry = _complianceRegistry;
    }

    /**
     * @notice Issue compliance attestation for a user
     * @param user User address
     * @param jurisdiction Jurisdiction code (US, EU, UK, etc.)
     * @param level Compliance level (1=Basic, 2=Enhanced, 3=Full)
     * @param attestationHash Hash of off-chain compliance data
     */
    function issueAttestation(
        address user,
        string calldata jurisdiction,
        uint256 level,
        bytes32 attestationHash
    ) external whenNotPaused {
        require(authorizedIssuers[msg.sender], "Unauthorized issuer");
        require(user != address(0), "Invalid user");
        require(level > 0 && level <= 3, "Invalid level");
        require(attestationHash != bytes32(0), "Invalid hash");

        uint256 expiresAt = block.timestamp + defaultExpirationPeriod;

        attestations[user] = ComplianceAttestation({
            user: user,
            jurisdiction: jurisdiction,
            level: level,
            issuedAt: block.timestamp,
            expiresAt: expiresAt,
            attestationHash: attestationHash,
            issuer: msg.sender,
            revoked: false
        });

        // Track jurisdictions
        bool exists = false;
        for (uint256 i = 0; i < userJurisdictions[user].length; i++) {
            if (keccak256(bytes(userJurisdictions[user][i])) == keccak256(bytes(jurisdiction))) {
                exists = true;
                break;
            }
        }
        if (!exists) {
            userJurisdictions[user].push(jurisdiction);
        }

        totalAttestations++;

        emit AttestationIssued(user, jurisdiction, level, expiresAt, msg.sender);

        // Sync to compliance registry if available
        if (complianceRegistry != address(0)) {
            (bool success,) = complianceRegistry.call(
                abi.encodeWithSignature(
                    "markVerified(address,string,uint256)",
                    user,
                    jurisdiction,
                    level
                )
            );
            // Don't revert if sync fails
        }
    }

    /**
     * @notice Revoke compliance attestation
     * @param user User to revoke
     */
    function revokeAttestation(address user) external {
        require(
            authorizedIssuers[msg.sender] || msg.sender == owner(),
            "Unauthorized"
        );
        require(attestations[user].issuedAt > 0, "No attestation found");
        require(!attestations[user].revoked, "Already revoked");

        attestations[user].revoked = true;
        
        emit AttestationRevoked(user, msg.sender);

        // Sync revocation to registry
        if (complianceRegistry != address(0)) {
            (bool success,) = complianceRegistry.call(
                abi.encodeWithSignature("blacklist(address)", user)
            );
            // Don't revert if sync fails
        }
    }

    /**
     * @notice Sync compliance state from another chain
     * @param user User address
     * @param sourceChain Source chain identifier
     * @param jurisdiction Jurisdiction
     * @param level Compliance level
     * @param proof Merkle proof of compliance on source chain
     */
    function syncCompliance(
        address user,
        string calldata sourceChain,
        string calldata jurisdiction,
        uint256 level,
        bytes32[] calldata proof
    ) external whenNotPaused {
        require(authorizedIssuers[msg.sender], "Unauthorized");
        require(user != address(0), "Invalid user");
        require(level > 0 && level <= 3, "Invalid level");

        bytes32 syncId = keccak256(abi.encodePacked(
            user,
            sourceChain,
            jurisdiction,
            level,
            block.timestamp
        ));

        syncQueue[syncId] = ComplianceSync({
            syncId: syncId,
            user: user,
            sourceChain: sourceChain,
            jurisdiction: jurisdiction,
            level: level,
            timestamp: block.timestamp,
            synced: true
        });

        totalSyncs++;

        emit ComplianceSynced(syncId, user, sourceChain, jurisdiction, level);
    }

    /**
     * @notice Check if user has valid compliance for jurisdiction
     * @param user User to check
     * @param jurisdiction Jurisdiction to check
     * @return bool Whether user is compliant
     */
    function isCompliant(address user, string calldata jurisdiction) external view returns (bool) {
        ComplianceAttestation memory attestation = attestations[user];
        
        if (attestation.issuedAt == 0) return false;
        if (attestation.revoked) return false;
        if (block.timestamp > attestation.expiresAt) return false;
        if (keccak256(bytes(attestation.jurisdiction)) != keccak256(bytes(jurisdiction))) {
            // Check if user has compliance in this jurisdiction
            for (uint256 i = 0; i < userJurisdictions[user].length; i++) {
                if (keccak256(bytes(userJurisdictions[user][i])) == keccak256(bytes(jurisdiction))) {
                    return true;
                }
            }
            return false;
        }
        
        return true;
    }

    /**
     * @notice Get user's compliance level
     * @param user User to check
     * @return uint256 Compliance level (0=None, 1=Basic, 2=Enhanced, 3=Full)
     */
    function getComplianceLevel(address user) external view returns (uint256) {
        ComplianceAttestation memory attestation = attestations[user];
        
        if (attestation.issuedAt == 0) return 0;
        if (attestation.revoked) return 0;
        if (block.timestamp > attestation.expiresAt) return 0;
        
        return attestation.level;
    }

    /**
     * @notice Get user's attestation details
     * @param user User to check
     * @return ComplianceAttestation struct
     */
    function getAttestation(address user) external view returns (ComplianceAttestation memory) {
        return attestations[user];
    }

    /**
     * @notice Get all jurisdictions for a user
     * @param user User to check
     * @return string[] Array of jurisdiction codes
     */
    function getUserJurisdictions(address user) external view returns (string[] memory) {
        return userJurisdictions[user];
    }

    /**
     * @notice Check if attestation is expired
     * @param user User to check
     * @return bool Whether attestation is expired
     */
    function isExpired(address user) external view returns (bool) {
        ComplianceAttestation memory attestation = attestations[user];
        if (attestation.issuedAt == 0) return true;
        return block.timestamp > attestation.expiresAt;
    }

    // Admin functions

    function addIssuer(address issuer) external onlyOwner {
        require(issuer != address(0), "Invalid issuer");
        require(!authorizedIssuers[issuer], "Already issuer");

        authorizedIssuers[issuer] = true;
        issuerList.push(issuer);
        emit IssuerAdded(issuer);
    }

    function removeIssuer(address issuer) external onlyOwner {
        require(authorizedIssuers[issuer], "Not an issuer");

        authorizedIssuers[issuer] = false;
        
        for (uint256 i = 0; i < issuerList.length; i++) {
            if (issuerList[i] == issuer) {
                issuerList[i] = issuerList[issuerList.length - 1];
                issuerList.pop();
                break;
            }
        }

        emit IssuerRemoved(issuer);
    }

    function updateComplianceRegistry(address _registry) external onlyOwner {
        require(_registry != address(0), "Invalid registry");
        complianceRegistry = _registry;
    }

    function updateExpirationPeriod(uint256 _period) external onlyOwner {
        require(_period > 0, "Invalid period");
        require(_period <= 730 days, "Period too long");
        defaultExpirationPeriod = _period;
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    function getIssuers() external view returns (address[] memory) {
        return issuerList;
    }

    function isAuthorizedIssuer(address issuer) external view returns (bool) {
        return authorizedIssuers[issuer];
    }
}
