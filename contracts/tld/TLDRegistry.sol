// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "../lib/UnykornRWABase.sol";

/**
 * @title TLDRegistry
 * @notice Canonical registry for all TLD verticals on Unykorn L1
 * @dev Each TLD represents an industry vertical (.ai, .oil, .sports, etc.)
 */
contract TLDRegistry is UnykornRWABase {
    struct TLDInfo {
        string label;                  // "ai", "oil", "sports"
        string category;               // "tech", "energy", "sports"
        address masterOwner;           // ERC-6551 vault for master franchise
        address tldMasterNft;          // soulbound NFT contract
        address franchiseNft;          // franchise slot NFT contract
        address xContractTemplate;     // default revenue split template
        uint256 maxFranchises;         // scarcity limit per TLD
        uint256 franchisesIssued;      // current count
        bool active;                   // can create new franchises
        bool premium;                  // high-value vertical
        uint256 createdAt;
    }

    struct XContractDefaults {
        uint256 protocolBps;           // basis points (10% = 1000)
        uint256 tldMasterBps;          // basis points (5% = 500)
        uint256 validatorBps;          // basis points (5% = 500)
        uint256 operatorBps;           // basis points (80% = 8000)
    }

    // TLD ID => TLD Info
    mapping(uint256 => TLDInfo) public tlds;
    
    // Label => TLD ID (for lookups)
    mapping(string => uint256) public labelToTldId;
    
    // TLD ID => Default revenue splits
    mapping(uint256 => XContractDefaults) public xContractDefaults;
    
    // Total TLDs created
    uint256 public totalTlds;

    event TLDCreated(
        uint256 indexed tldId,
        string label,
        string category,
        address masterOwner,
        uint256 maxFranchises
    );

    event TLDUpdated(
        uint256 indexed tldId,
        address masterOwner,
        bool active
    );

    event FranchiseIssued(
        uint256 indexed tldId,
        uint256 franchiseId,
        address operator
    );

    event XContractDefaultsSet(
        uint256 indexed tldId,
        uint256 protocolBps,
        uint256 tldMasterBps,
        uint256 validatorBps,
        uint256 operatorBps
    );

    constructor(address _systemConfig) UnykornRWABase(_systemConfig) {}

    /**
     * @notice Create a new TLD vertical
     * @dev Only protocol admin can create TLDs
     */
    function createTLD(
        string memory label,
        string memory category,
        address masterOwner,
        address tldMasterNft,
        address franchiseNft,
        uint256 maxFranchises,
        bool premium
    ) external onlyProtocolAdmin returns (uint256 tldId) {
        require(bytes(label).length > 0, "Empty label");
        require(labelToTldId[label] == 0, "TLD exists");
        require(masterOwner != address(0), "Invalid master owner");

        tldId = ++totalTlds;

        tlds[tldId] = TLDInfo({
            label: label,
            category: category,
            masterOwner: masterOwner,
            tldMasterNft: tldMasterNft,
            franchiseNft: franchiseNft,
            xContractTemplate: address(0), // set later
            maxFranchises: maxFranchises,
            franchisesIssued: 0,
            active: true,
            premium: premium,
            createdAt: block.timestamp
        });

        labelToTldId[label] = tldId;

        // Set default revenue splits (can be customized per TLD)
        xContractDefaults[tldId] = XContractDefaults({
            protocolBps: 1000,   // 10%
            tldMasterBps: 500,   // 5%
            validatorBps: 500,   // 5%
            operatorBps: 8000    // 80%
        });

        emit TLDCreated(tldId, label, category, masterOwner, maxFranchises);
        emit XContractDefaultsSet(tldId, 1000, 500, 500, 8000);
    }

    /**
     * @notice Update TLD configuration
     */
    function updateTLD(
        uint256 tldId,
        address newMasterOwner,
        bool active
    ) external onlyProtocolAdmin {
        require(tldId > 0 && tldId <= totalTlds, "Invalid TLD");
        
        TLDInfo storage tld = tlds[tldId];
        tld.masterOwner = newMasterOwner;
        tld.active = active;

        emit TLDUpdated(tldId, newMasterOwner, active);
    }

    /**
     * @notice Set custom xContract revenue splits for a TLD
     */
    function setXContractDefaults(
        uint256 tldId,
        uint256 protocolBps,
        uint256 tldMasterBps,
        uint256 validatorBps,
        uint256 operatorBps
    ) external onlyProtocolAdmin {
        require(tldId > 0 && tldId <= totalTlds, "Invalid TLD");
        require(
            protocolBps + tldMasterBps + validatorBps + operatorBps == 10000,
            "Must sum to 100%"
        );

        xContractDefaults[tldId] = XContractDefaults({
            protocolBps: protocolBps,
            tldMasterBps: tldMasterBps,
            validatorBps: validatorBps,
            operatorBps: operatorBps
        });

        emit XContractDefaultsSet(tldId, protocolBps, tldMasterBps, validatorBps, operatorBps);
    }

    /**
     * @notice Record a franchise issuance
     * @dev Called by FranchiseSlotNFT contract
     */
    function recordFranchiseIssued(
        uint256 tldId,
        uint256 franchiseId,
        address operator
    ) external {
        require(tldId > 0 && tldId <= totalTlds, "Invalid TLD");
        TLDInfo storage tld = tlds[tldId];
        require(msg.sender == tld.franchiseNft, "Only franchise NFT");
        require(tld.active, "TLD not active");
        require(tld.franchisesIssued < tld.maxFranchises, "Max franchises reached");

        tld.franchisesIssued++;

        emit FranchiseIssued(tldId, franchiseId, operator);
    }

    /**
     * @notice Get TLD info by label
     */
    function getTldByLabel(string memory label) external view returns (TLDInfo memory) {
        uint256 tldId = labelToTldId[label];
        require(tldId > 0, "TLD not found");
        return tlds[tldId];
    }

    /**
     * @notice Get default revenue splits for a TLD
     */
    function getXContractDefaults(uint256 tldId) 
        external 
        view 
        returns (XContractDefaults memory) 
    {
        require(tldId > 0 && tldId <= totalTlds, "Invalid TLD");
        return xContractDefaults[tldId];
    }

    /**
     * @notice Check if TLD can issue more franchises
     */
    function canIssueFranchise(uint256 tldId) external view returns (bool) {
        if (tldId == 0 || tldId > totalTlds) return false;
        TLDInfo memory tld = tlds[tldId];
        return tld.active && tld.franchisesIssued < tld.maxFranchises;
    }

    /**
     * @notice Get franchise availability stats
     */
    function getFranchiseStats(uint256 tldId) 
        external 
        view 
        returns (
            uint256 issued,
            uint256 max,
            uint256 available,
            bool canIssue
        ) 
    {
        require(tldId > 0 && tldId <= totalTlds, "Invalid TLD");
        TLDInfo memory tld = tlds[tldId];
        
        issued = tld.franchisesIssued;
        max = tld.maxFranchises;
        available = max > issued ? max - issued : 0;
        canIssue = tld.active && available > 0;
    }
}
