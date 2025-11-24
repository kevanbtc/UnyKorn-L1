// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./UnykornTreasury.sol";

/**
 * @title TreasuryReporter
 * @notice Generates on-chain verifiable treasury reports
 * @dev Used by explorer to display real-time chain value
 */
contract TreasuryReporter {
    UnykornTreasury public treasury;
    
    struct ChainValueReport {
        uint256 timestamp;
        uint256 totalTreasuryETH;
        uint256 lockedTreasuryETH;
        uint256 availableTreasuryETH;
        uint256 totalVaults;
        uint256 blockNumber;
        bytes32 reportHash;
    }
    
    mapping(uint256 => ChainValueReport) public reports;
    uint256 public reportCount;
    
    event ReportGenerated(uint256 indexed reportId, uint256 totalValue, uint256 blockNumber);
    
    constructor(address treasuryAddress) {
        treasury = UnykornTreasury(payable(treasuryAddress));
    }
    
    /**
     * @notice Generate real-time treasury report
     * @dev Can be called by anyone for transparency
     */
    function generateReport() external returns (uint256) {
        (uint256 total, uint256 locked, uint256 available) = treasury.getTreasuryValue();
        uint256 vaultCount = treasury.vaultCount();
        
        bytes32 reportHash = keccak256(abi.encodePacked(
            block.timestamp,
            total,
            locked,
            available,
            vaultCount,
            block.number
        ));
        
        uint256 reportId = reportCount++;
        reports[reportId] = ChainValueReport({
            timestamp: block.timestamp,
            totalTreasuryETH: total,
            lockedTreasuryETH: locked,
            availableTreasuryETH: available,
            totalVaults: vaultCount,
            blockNumber: block.number,
            reportHash: reportHash
        });
        
        emit ReportGenerated(reportId, total, block.number);
        return reportId;
    }
    
    /**
     * @notice Get latest report
     */
    function getLatestReport() external view returns (ChainValueReport memory) {
        require(reportCount > 0, "No reports generated");
        return reports[reportCount - 1];
    }
    
    /**
     * @notice Get current chain value (view function for explorer)
     */
    function getCurrentChainValue() external view returns (
        uint256 totalETH,
        uint256 lockedETH,
        uint256 availableETH,
        uint256 vaults
    ) {
        (totalETH, lockedETH, availableETH) = treasury.getTreasuryValue();
        vaults = treasury.vaultCount();
    }
}
