// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IPrivacyController
 * @notice Interface for sovereign privacy control system
 * @dev Implements black-box nation-state privacy model
 */
interface IPrivacyController {
    
    /// @notice Privacy levels for different system components
    enum PrivacyLevel {
        PUBLIC,         // Full visibility
        AGGREGATE,      // Only totals visible
        CONFIDENTIAL,   // Admin only
        CLASSIFIED      // Root key only
    }
    
    /// @notice Solvency attestation structure (public-facing)
    struct SolvencyAttestation {
        bool isSolvent;              // Boolean status only
        uint256 collateralRatio;     // Percentage (e.g., 12800 = 128%)
        uint256 lastUpdateBlock;     // Timestamp of last verification
        bytes32 attestationHash;     // Cryptographic proof
    }
    
    /// @notice Reserve snapshot structure (internal only)
    struct ReserveSnapshot {
        uint256 totalReservesUSD;    // Private - never exposed
        uint256 totalLiabilitiesUSD; // Private - never exposed
        uint256 timestamp;
        bytes32 proofHash;
        address[] validators;        // Private - oracle addresses
    }
    
    // Events (minimal information leakage)
    event SolvencyUpdated(bool isSolvent, uint256 collateralRatio);
    event PrivacyLevelChanged(address indexed component, PrivacyLevel newLevel);
    event EmergencyPrivacyMode(bool activated);
    
    // Public functions (aggregate data only)
    function getSolvencyAttestation() external view returns (SolvencyAttestation memory);
    function isSystemSolvent() external view returns (bool);
    function getCollateralRatio() external view returns (uint256);
    
    // Admin functions (controlled access)
    function updateSolvency(uint256 totalReserves, uint256 totalLiabilities, bytes32 proofHash) external;
    function setPrivacyLevel(address component, PrivacyLevel level) external;
    function emergencyPrivacyMode(bool activate) external;
}
