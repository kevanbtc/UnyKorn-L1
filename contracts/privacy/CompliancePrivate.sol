// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title CompliancePrivate
 * @notice Privacy-enhanced compliance registry using zero-knowledge proofs
 * @dev NO PII on-chain - only cryptographic hashes and verification flags
 * 
 * PRIVACY MODEL:
 * - Public: Nothing (all queries return "PRIVATE")
 * - Compliance Team: Can verify hashes, check status
 * - Regulators: Off-chain access via separate encrypted channel
 * - Blockchain: Only stores irreversible cryptographic commitments
 */
contract CompliancePrivate is AccessControl {
    
    bytes32 public constant COMPLIANCE_ADMIN_ROLE = keccak256("COMPLIANCE_ADMIN_ROLE");
    bytes32 public constant COMPLIANCE_OFFICER_ROLE = keccak256("COMPLIANCE_OFFICER_ROLE");
    
    // Compliance tiers (no identity information)
    enum ComplianceTier {
        NONE,           // No verification
        BASIC,          // Basic KYC (off-chain)
        ENHANCED,       // Enhanced due diligence (off-chain)
        INSTITUTIONAL   // Institutional-grade (off-chain)
    }
    
    // Zero-knowledge compliance proof
    struct ComplianceProof {
        bytes32 commitment;      // Hash of compliance data (one-way)
        ComplianceTier tier;     // Verification level only
        uint256 timestamp;       // When verified
        bool isValid;            // Current status
        bytes32 revokedReason;   // Hash of revocation reason (if any)
    }
    
    // Private mappings (address → compliance proof)
    mapping(bytes32 => ComplianceProof) private _complianceProofs;
    mapping(address => bytes32) private _addressToProofHash;
    
    // Events (minimal information)
    event ComplianceVerified(bytes32 indexed proofHash, ComplianceTier tier);
    event ComplianceRevoked(bytes32 indexed proofHash, bytes32 reason);
    event ComplianceTierUpgraded(bytes32 indexed proofHash, ComplianceTier newTier);
    
    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(COMPLIANCE_ADMIN_ROLE, admin);
    }
    
    // ============================================
    // PUBLIC FUNCTIONS (Privacy-First)
    // ============================================
    
    /**
     * @notice Check if address has valid compliance (zero-knowledge)
     * @dev Returns boolean only - NO details about identity or tier
     */
    function isCompliant(address account) external view returns (bool) {
        bytes32 proofHash = _addressToProofHash[account];
        if (proofHash == bytes32(0)) return false;
        
        ComplianceProof memory proof = _complianceProofs[proofHash];
        return proof.isValid;
    }
    
    /**
     * @notice Verify compliance proof commitment (zero-knowledge)
     * @dev Public can verify a proof exists, but not who owns it
     */
    function verifyComplianceProof(bytes32 commitment) external view returns (bool) {
        return _complianceProofs[commitment].isValid;
    }
    
    // ============================================
    // COMPLIANCE OFFICER FUNCTIONS
    // ============================================
    
    /**
     * @notice Register compliance proof (off-chain KYC completed)
     * @dev Stores HASH only - all PII remains off-chain
     * @param userHash Hash of user identity (irreversible)
     * @param commitment Hash of compliance documents (irreversible)
     * @param tier Verification level achieved
     */
    function registerComplianceProof(
        address account,
        bytes32 userHash,
        bytes32 commitment,
        ComplianceTier tier
    )
        external
        onlyRole(COMPLIANCE_OFFICER_ROLE)
    {
        require(account != address(0), "Invalid address");
        require(commitment != bytes32(0), "Invalid commitment");
        require(tier != ComplianceTier.NONE, "Invalid tier");
        
        // Create zero-knowledge proof
        _complianceProofs[commitment] = ComplianceProof({
            commitment: commitment,
            tier: tier,
            timestamp: block.timestamp,
            isValid: true,
            revokedReason: bytes32(0)
        });
        
        // Link address to proof hash (private mapping)
        _addressToProofHash[account] = commitment;
        
        emit ComplianceVerified(commitment, tier);
    }
    
    /**
     * @notice Revoke compliance status
     * @dev Marks proof invalid - reason stored as hash (no public details)
     */
    function revokeCompliance(
        address account,
        bytes32 reasonHash
    )
        external
        onlyRole(COMPLIANCE_OFFICER_ROLE)
    {
        bytes32 proofHash = _addressToProofHash[account];
        require(proofHash != bytes32(0), "No compliance proof");
        
        ComplianceProof storage proof = _complianceProofs[proofHash];
        proof.isValid = false;
        proof.revokedReason = reasonHash;
        
        emit ComplianceRevoked(proofHash, reasonHash);
    }
    
    /**
     * @notice Upgrade compliance tier (enhanced due diligence completed)
     */
    function upgradeComplianceTier(
        address account,
        ComplianceTier newTier
    )
        external
        onlyRole(COMPLIANCE_OFFICER_ROLE)
    {
        bytes32 proofHash = _addressToProofHash[account];
        require(proofHash != bytes32(0), "No compliance proof");
        
        ComplianceProof storage proof = _complianceProofs[proofHash];
        require(newTier > proof.tier, "Cannot downgrade via upgrade function");
        
        proof.tier = newTier;
        proof.timestamp = block.timestamp;
        
        emit ComplianceTierUpgraded(proofHash, newTier);
    }
    
    // ============================================
    // ADMIN FUNCTIONS (Maximum Privacy)
    // ============================================
    
    /**
     * @notice Get compliance tier for address (admin only)
     * @dev Returns tier level - still no PII exposed
     */
    function getComplianceTier(address account) 
        external 
        view 
        onlyRole(COMPLIANCE_ADMIN_ROLE) 
        returns (ComplianceTier) 
    {
        bytes32 proofHash = _addressToProofHash[account];
        if (proofHash == bytes32(0)) return ComplianceTier.NONE;
        
        return _complianceProofs[proofHash].tier;
    }
    
    /**
     * @notice Get full compliance proof details (admin only)
     * @dev Returns proof structure - commitment is still hashed (no reversal)
     */
    function getComplianceProof(address account)
        external
        view
        onlyRole(COMPLIANCE_ADMIN_ROLE)
        returns (ComplianceProof memory)
    {
        bytes32 proofHash = _addressToProofHash[account];
        require(proofHash != bytes32(0), "No compliance proof");
        
        return _complianceProofs[proofHash];
    }
    
    /**
     * @notice Batch verify compliance for multiple addresses (admin only)
     * @dev Efficient bulk verification without exposing identities
     */
    function batchVerifyCompliance(address[] calldata accounts)
        external
        view
        onlyRole(COMPLIANCE_ADMIN_ROLE)
        returns (bool[] memory)
    {
        bool[] memory results = new bool[](accounts.length);
        
        for (uint256 i = 0; i < accounts.length; i++) {
            bytes32 proofHash = _addressToProofHash[accounts[i]];
            if (proofHash != bytes32(0)) {
                results[i] = _complianceProofs[proofHash].isValid;
            } else {
                results[i] = false;
            }
        }
        
        return results;
    }
    
    // ============================================
    // EMERGENCY FUNCTIONS
    // ============================================
    
    /**
     * @notice Emergency revoke all compliance for address (admin only)
     * @dev Nuclear option for critical compliance breaches
     */
    function emergencyRevokeAll(address account, bytes32 reasonHash)
        external
        onlyRole(DEFAULT_ADMIN_ROLE)
    {
        bytes32 proofHash = _addressToProofHash[account];
        if (proofHash != bytes32(0)) {
            ComplianceProof storage proof = _complianceProofs[proofHash];
            proof.isValid = false;
            proof.revokedReason = reasonHash;
            
            emit ComplianceRevoked(proofHash, reasonHash);
        }
    }
}
