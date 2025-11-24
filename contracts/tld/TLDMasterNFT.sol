// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title TLDMasterNFT
 * @notice Soulbound NFT representing exclusive rights to a TLD vertical
 * @dev Each token = one industry lane (e.g., .ai, .oil, .sports)
 *      Tokens are non-transferable except by governance (for slashing/repossession)
 */
contract TLDMasterNFT is ERC721URIStorage, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant GOVERNANCE_ROLE = keccak256("GOVERNANCE_ROLE");

    address public systemConfig;
    address public tldRegistry;

    struct MasterMetadata {
        uint256 tldId;              // Maps to TLDRegistry
        string label;               // "ai", "oil", etc.
        string category;            // "tech", "energy", etc.
        uint256 franchisesIssued;   // Dynamic stat
        uint256 totalVolume;        // Aggregate volume (off-chain or oracle)
        uint256 yieldGenerated;     // Aggregate yield
        uint256 mintedAt;
    }

    // Token ID => Master metadata
    mapping(uint256 => MasterMetadata) public masterMetadata;

    // TLD ID => Token ID (1:1 mapping)
    mapping(uint256 => uint256) public tldIdToTokenId;

    uint256 public totalSupply;

    event MasterMinted(
        uint256 indexed tokenId,
        uint256 indexed tldId,
        string label,
        address to
    );

    event MasterTransferred(
        uint256 indexed tokenId,
        address from,
        address to,
        string reason
    );

    event StatsUpdated(
        uint256 indexed tokenId,
        uint256 franchisesIssued,
        uint256 totalVolume,
        uint256 yieldGenerated
    );

    modifier onlyGovernance() {
        require(hasRole(GOVERNANCE_ROLE, msg.sender), "Only governance");
        _;
    }

    constructor(
        address _systemConfig,
        address _tldRegistry
    ) ERC721("Unykorn TLD Master", "UNY-TLD") {
        require(_systemConfig != address(0), "Invalid system config");
        require(_tldRegistry != address(0), "Invalid registry");

        systemConfig = _systemConfig;
        tldRegistry = _tldRegistry;

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
        _grantRole(GOVERNANCE_ROLE, msg.sender);
    }

    /**
     * @notice Mint a TLD Master NFT
     * @dev Only callable by MINTER_ROLE (typically TLDRegistry)
     */
    function mintMaster(
        address to,
        uint256 tldId,
        string memory label,
        string memory category,
        string memory tokenURI_
    ) external onlyRole(MINTER_ROLE) returns (uint256 tokenId) {
        require(to != address(0), "Invalid recipient");
        require(tldIdToTokenId[tldId] == 0, "TLD already minted");

        tokenId = ++totalSupply;

        _safeMint(to, tokenId);
        _setTokenURI(tokenId, tokenURI_);

        masterMetadata[tokenId] = MasterMetadata({
            tldId: tldId,
            label: label,
            category: category,
            franchisesIssued: 0,
            totalVolume: 0,
            yieldGenerated: 0,
            mintedAt: block.timestamp
        });

        tldIdToTokenId[tldId] = tokenId;

        emit MasterMinted(tokenId, tldId, label, to);
    }

    /**
     * @notice Update dynamic stats for a TLD Master
     * @dev Called by oracles or authorized reporters
     */
    function updateStats(
        uint256 tokenId,
        uint256 franchisesIssued,
        uint256 totalVolume,
        uint256 yieldGenerated
    ) external onlyRole(MINTER_ROLE) {
        require(_exists(tokenId), "Token not found");

        MasterMetadata storage meta = masterMetadata[tokenId];
        meta.franchisesIssued = franchisesIssued;
        meta.totalVolume = totalVolume;
        meta.yieldGenerated = yieldGenerated;

        emit StatsUpdated(tokenId, franchisesIssued, totalVolume, yieldGenerated);
    }

    /**
     * @notice Override transfer functions to enforce soulbound mechanics
     * @dev Only governance can transfer (for repossession/slashing)
     */
    function _beforeTokenTransfer(
        address from,
        address to,
        uint256 tokenId,
        uint256 batchSize
    ) internal virtual override {
        super._beforeTokenTransfer(from, to, tokenId, batchSize);

        // Allow minting (from == 0) and burning (to == 0)
        if (from == address(0) || to == address(0)) {
            return;
        }

        // Otherwise, only governance can transfer (repossession/emergency)
        require(
            hasRole(GOVERNANCE_ROLE, msg.sender),
            "SOULBOUND: Only governance can transfer"
        );

        emit MasterTransferred(tokenId, from, to, "Governance action");
    }

    /**
     * @notice Explicitly block approvals to reinforce soulbound nature
     */
    function approve(address, uint256) public virtual override {
        revert("SOULBOUND: Approvals disabled");
    }

    function setApprovalForAll(address, bool) public virtual override {
        revert("SOULBOUND: Approvals disabled");
    }

    /**
     * @notice Emergency transfer by governance (slashing, repossession)
     */
    function governanceTransfer(
        uint256 tokenId,
        address newOwner,
        string memory reason
    ) external onlyGovernance {
        require(_exists(tokenId), "Token not found");
        require(newOwner != address(0), "Invalid new owner");

        address currentOwner = ownerOf(tokenId);
        _transfer(currentOwner, newOwner, tokenId);

        emit MasterTransferred(tokenId, currentOwner, newOwner, reason);
    }

    /**
     * @notice Get master metadata
     */
    function getMasterMetadata(uint256 tokenId) 
        external 
        view 
        returns (MasterMetadata memory) 
    {
        require(_exists(tokenId), "Token not found");
        return masterMetadata[tokenId];
    }

    /**
     * @notice Get token ID for a TLD
     */
    function getTokenIdForTld(uint256 tldId) external view returns (uint256) {
        uint256 tokenId = tldIdToTokenId[tldId];
        require(tokenId > 0, "TLD not minted");
        return tokenId;
    }

    /**
     * @notice Check if token exists
     */
    function _exists(uint256 tokenId) internal view returns (bool) {
        return _ownerOf(tokenId) != address(0);
    }

    /**
     * @notice Support interfaces
     */
    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC721URIStorage, AccessControl)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
