// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title MockComplianceRegistry
 * @notice God Mode compliance registry for bridge testing
 * @dev Always returns true for compliance checks - USE ONLY IN TESTS
 */
contract MockComplianceRegistry {
    function canTransfer(address, address, uint256) external pure returns (bool) {
        return true;
    }
    
    function isBlacklisted(address) external pure returns (bool) {
        return false;
    }
    
    function isWhitelisted(address) external pure returns (bool) {
        return true;
    }
    
    function removeFromWhitelist(address) external pure {
        // No-op for mock
    }
}
