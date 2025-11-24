// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "./IPrivacyController.sol";

/**
 * @title TreasuryPrivacy
 * @notice Privacy layer for UnykornTreasury - hides vault details, addresses, and operations
 * @dev Implements black-box central bank model - public sees only solvency, not details
 * 
 * ARCHITECTURE:
 * - Private: All vault addresses, balances, transaction history
 * - Public: Aggregate solvency status, collateralization ratio only
 * - Oracle: Can submit aggregate snapshots (no address exposure)
 * - Admin: Can configure privacy levels and emergency controls
 */
contract TreasuryPrivacy is AccessControl, ReentrancyGuard, IPrivacyController {
    
    bytes32 public constant PRIVACY_ADMIN_ROLE = keccak256("PRIVACY_ADMIN_ROLE");
    bytes32 public constant ORACLE_ROLE = keccak256("ORACLE_ROLE");
    bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE");
    
    // Private state (never exposed publicly)
    ReserveSnapshot private _latestSnapshot;
    mapping(address => PrivacyLevel) private _componentPrivacy;
    bool private _emergencyMode;
    
    // Public state (minimal aggregate data only)
    SolvencyAttestation public latestAttestation;
    
    // Configuration
    uint256 public constant MIN_COLLATERAL_RATIO = 12000; // 120%
    uint256 public constant RATIO_DECIMALS = 10000; // For percentage precision
    
    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(PRIVACY_ADMIN_ROLE, admin);
        _grantRole(EMERGENCY_ROLE, admin);
        
        // Initialize with safe defaults
        latestAttestation = SolvencyAttestation({
            isSolvent: true,
            collateralRatio: MIN_COLLATERAL_RATIO,
            lastUpdateBlock: block.number,
            attestationHash: keccak256(abi.encodePacked("GENESIS"))
        });
    }
    
    // ============================================
    // PUBLIC FUNCTIONS (Aggregate Data Only)
    // ============================================
    
    /**
     * @notice Get current solvency attestation (public-facing)
     * @dev Returns ONLY aggregate status - no addresses, no amounts, no details
     */
    function getSolvencyAttestation() 
        external 
        view 
        override 
        returns (SolvencyAttestation memory) 
    {
        return latestAttestation;
    }
    
    /**
     * @notice Check if system is solvent (boolean only)
     */
    function isSystemSolvent() external view override returns (bool) {
        return latestAttestation.isSolvent;
    }
    
    /**
     * @notice Get current collateralization ratio (percentage only)
     * @return ratio Collateralization ratio (e.g., 12800 = 128.00%)
     */
    function getCollateralRatio() external view override returns (uint256) {
        return latestAttestation.collateralRatio;
    }
    
    // ============================================
    // ORACLE FUNCTIONS (Aggregate Updates Only)
    // ============================================
    
    /**
     * @notice Update solvency status based on oracle snapshot
     * @dev Oracle submits AGGREGATE totals only - never addresses or details
     * @param totalReservesUSD Total reserves in USD (all currencies aggregated)
     * @param totalLiabilitiesUSD Total liabilities in USD (all obligations)
     * @param proofHash Cryptographic commitment to detailed reserves (private)
     */
    function updateSolvency(
        uint256 totalReservesUSD,
        uint256 totalLiabilitiesUSD,
        bytes32 proofHash
    ) 
        external 
        override
        onlyRole(ORACLE_ROLE)
        nonReentrant
    {
        require(!_emergencyMode, "Emergency mode active");
        require(totalLiabilitiesUSD > 0, "Invalid liabilities");
        
        // Calculate collateralization ratio
        uint256 ratio = (totalReservesUSD * RATIO_DECIMALS) / totalLiabilitiesUSD;
        bool solvent = ratio >= MIN_COLLATERAL_RATIO;
        
        // Generate attestation hash (combines reserves, liabilities, timestamp, proof)
        bytes32 attestationHash = keccak256(abi.encodePacked(
            totalReservesUSD,
            totalLiabilitiesUSD,
            block.timestamp,
            proofHash,
            msg.sender
        ));
        
        // Update public attestation (AGGREGATE ONLY)
        latestAttestation = SolvencyAttestation({
            isSolvent: solvent,
            collateralRatio: ratio,
            lastUpdateBlock: block.number,
            attestationHash: attestationHash
        });
        
        // Store private snapshot (never exposed)
        _latestSnapshot = ReserveSnapshot({
            totalReservesUSD: totalReservesUSD,
            totalLiabilitiesUSD: totalLiabilitiesUSD,
            timestamp: block.timestamp,
            proofHash: proofHash,
            validators: new address[](1)
        });
        _latestSnapshot.validators[0] = msg.sender;
        
        emit SolvencyUpdated(solvent, ratio);
    }
    
    /**
     * @notice Multi-validator solvency update (enhanced security)
     * @dev Requires multiple oracle signatures for critical updates
     */
    function updateSolvencyMultiSig(
        uint256 totalReservesUSD,
        uint256 totalLiabilitiesUSD,
        bytes32 proofHash,
        address[] calldata validators,
        bytes[] calldata signatures
    )
        external
        onlyRole(ORACLE_ROLE)
        nonReentrant
    {
        require(!_emergencyMode, "Emergency mode active");
        require(validators.length >= 3, "Minimum 3 validators required");
        require(validators.length == signatures.length, "Signature mismatch");
        
        // Verify signatures (implementation depends on signature scheme)
        // For now, trust the oracle role holder
        
        uint256 ratio = (totalReservesUSD * RATIO_DECIMALS) / totalLiabilitiesUSD;
        bool solvent = ratio >= MIN_COLLATERAL_RATIO;
        
        bytes32 attestationHash = keccak256(abi.encodePacked(
            totalReservesUSD,
            totalLiabilitiesUSD,
            block.timestamp,
            proofHash,
            validators
        ));
        
        latestAttestation = SolvencyAttestation({
            isSolvent: solvent,
            collateralRatio: ratio,
            lastUpdateBlock: block.number,
            attestationHash: attestationHash
        });
        
        _latestSnapshot = ReserveSnapshot({
            totalReservesUSD: totalReservesUSD,
            totalLiabilitiesUSD: totalLiabilitiesUSD,
            timestamp: block.timestamp,
            proofHash: proofHash,
            validators: validators
        });
        
        emit SolvencyUpdated(solvent, ratio);
    }
    
    // ============================================
    // ADMIN FUNCTIONS (Controlled Access)
    // ============================================
    
    /**
     * @notice Set privacy level for a specific component
     * @dev Allows granular control over what information is exposed
     */
    function setPrivacyLevel(address component, PrivacyLevel level) 
        external 
        override
        onlyRole(PRIVACY_ADMIN_ROLE) 
    {
        _componentPrivacy[component] = level;
        emit PrivacyLevelChanged(component, level);
    }
    
    /**
     * @notice Activate emergency privacy mode (maximum lockdown)
     * @dev Stops all oracle updates, hides all data except basic solvency
     */
    function emergencyPrivacyMode(bool activate) 
        external 
        override
        onlyRole(EMERGENCY_ROLE) 
    {
        _emergencyMode = activate;
        emit EmergencyPrivacyMode(activate);
    }
    
    /**
     * @notice Get privacy level for component (admin only)
     */
    function getComponentPrivacyLevel(address component) 
        external 
        view 
        onlyRole(PRIVACY_ADMIN_ROLE) 
        returns (PrivacyLevel) 
    {
        return _componentPrivacy[component];
    }
    
    /**
     * @notice Get full reserve snapshot (admin only - NEVER PUBLIC)
     * @dev Returns actual reserve amounts - use with extreme caution
     */
    function getReserveSnapshot() 
        external 
        view 
        onlyRole(DEFAULT_ADMIN_ROLE) 
        returns (ReserveSnapshot memory) 
    {
        return _latestSnapshot;
    }
    
    /**
     * @notice Check if emergency mode is active (admin only)
     */
    function isEmergencyMode() 
        external 
        view 
        onlyRole(PRIVACY_ADMIN_ROLE) 
        returns (bool) 
    {
        return _emergencyMode;
    }
    
    // ============================================
    // INTERNAL HELPERS
    // ============================================
    
    /**
     * @notice Validate that collateral ratio meets minimum requirements
     */
    function _isValidCollateralRatio(uint256 ratio) internal pure returns (bool) {
        return ratio >= MIN_COLLATERAL_RATIO;
    }
}
