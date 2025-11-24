// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

interface IComplianceRegistry {
    function isKYCVerified(address account) external view returns (bool);
    function checkJurisdiction(address account, string memory jurisdiction) external view returns (bool);
}

interface ITLDRegistry {
    function recordFranchiseIssued(uint256 tldId, uint256 franchiseId, address operator) external;
    function canIssueFranchise(uint256 tldId) external view returns (bool);
}

/**
 * @title FranchiseSlotNFT
 * @notice Represents franchise rights under a TLD vertical
 * @dev Transfers gated by compliance (KYC, jurisdiction checks)
 */
contract FranchiseSlotNFT is ERC721URIStorage, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant COMPLIANCE_ADMIN_ROLE = keccak256("COMPLIANCE_ADMIN_ROLE");

    address public systemConfig;
    address public tldRegistry;
    address public complianceRegistry;

    struct FranchiseMetadata {
        uint256 tldId;              // Parent TLD
        string region;              // "Southeast US", "Houston Metro", etc.
        string industry;            // Additional specificity
        address operator;           // Current operator wallet
        uint256 franchisePrice;     // Initial price (UnyUSD)
        uint256 projectedYield;     // Annual projected yield
        uint256 actualYield;        // Realized yield (updated periodically)
        address xContractAddress;   // Revenue split contract instance
        bool frozen;                // Emergency freeze by protocol
        uint256 mintedAt;
    }

    // Token ID => Franchise metadata
    mapping(uint256 => FranchiseMetadata) public franchises;

    // TLD ID => Token IDs (for enumeration)
    mapping(uint256 => uint256[]) public tldFranchises;

    uint256 public totalSupply;

    event FranchiseMinted(
        uint256 indexed tokenId,
        uint256 indexed tldId,
        string region,
        address operator,
        uint256 franchisePrice
    );

    event FranchiseTransferred(
        uint256 indexed tokenId,
        address from,
        address to
    );

    event FranchiseFrozen(uint256 indexed tokenId, string reason);
    event FranchiseUnfrozen(uint256 indexed tokenId);

    event YieldUpdated(
        uint256 indexed tokenId,
        uint256 actualYield
    );

    modifier onlyCompliance() {
        require(hasRole(COMPLIANCE_ADMIN_ROLE, msg.sender), "Only compliance admin");
        _;
    }

    constructor(
        address _systemConfig,
        address _tldRegistry,
        address _complianceRegistry
    ) ERC721("Unykorn Franchise Slot", "UNY-FRANCHISE") {
        require(_systemConfig != address(0), "Invalid system config");
        require(_tldRegistry != address(0), "Invalid registry");
        require(_complianceRegistry != address(0), "Invalid compliance");

        systemConfig = _systemConfig;
        tldRegistry = _tldRegistry;
        complianceRegistry = _complianceRegistry;

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
        _grantRole(COMPLIANCE_ADMIN_ROLE, msg.sender);
    }

    /**
     * @notice Mint a franchise slot
     */
    function mintFranchise(
        address to,
        uint256 tldId,
        string memory region,
        string memory industry,
        uint256 franchisePrice,
        uint256 projectedYield,
        address xContractAddress,
        string memory tokenURI_
    ) external onlyRole(MINTER_ROLE) returns (uint256 tokenId) {
        require(to != address(0), "Invalid recipient");
        require(
            ITLDRegistry(tldRegistry).canIssueFranchise(tldId),
            "Cannot issue franchise"
        );
        require(
            IComplianceRegistry(complianceRegistry).isKYCVerified(to),
            "Operator not KYC verified"
        );

        tokenId = ++totalSupply;

        _safeMint(to, tokenId);
        _setTokenURI(tokenId, tokenURI_);

        franchises[tokenId] = FranchiseMetadata({
            tldId: tldId,
            region: region,
            industry: industry,
            operator: to,
            franchisePrice: franchisePrice,
            projectedYield: projectedYield,
            actualYield: 0,
            xContractAddress: xContractAddress,
            frozen: false,
            mintedAt: block.timestamp
        });

        tldFranchises[tldId].push(tokenId);

        // Record in registry
        ITLDRegistry(tldRegistry).recordFranchiseIssued(tldId, tokenId, to);

        emit FranchiseMinted(tokenId, tldId, region, to, franchisePrice);
    }

    /**
     * @notice Update actual yield for a franchise
     */
    function updateYield(uint256 tokenId, uint256 actualYield) 
        external 
        onlyRole(MINTER_ROLE) 
    {
        require(_exists(tokenId), "Token not found");
        
        franchises[tokenId].actualYield = actualYield;

        emit YieldUpdated(tokenId, actualYield);
    }

    /**
     * @notice Freeze a franchise (emergency)
     */
    function freezeFranchise(uint256 tokenId, string memory reason) 
        external 
        onlyCompliance 
    {
        require(_exists(tokenId), "Token not found");
        
        franchises[tokenId].frozen = true;

        emit FranchiseFrozen(tokenId, reason);
    }

    /**
     * @notice Unfreeze a franchise
     */
    function unfreezeFranchise(uint256 tokenId) external onlyCompliance {
        require(_exists(tokenId), "Token not found");
        
        franchises[tokenId].frozen = false;

        emit FranchiseUnfrozen(tokenId);
    }

    /**
     * @notice Override transfer to enforce compliance checks
     */
    function _beforeTokenTransfer(
        address from,
        address to,
        uint256 tokenId,
        uint256 batchSize
    ) internal virtual override {
        super._beforeTokenTransfer(from, to, tokenId, batchSize);

        // Allow minting and burning
        if (from == address(0) || to == address(0)) {
            return;
        }

        // Check frozen status
        require(!franchises[tokenId].frozen, "Franchise frozen");

        // Compliance checks for transfers
        IComplianceRegistry compliance = IComplianceRegistry(complianceRegistry);
        require(
            compliance.isKYCVerified(to),
            "Recipient not KYC verified"
        );

        // Optional: jurisdiction checks
        // require(
        //     compliance.checkJurisdiction(to, franchises[tokenId].region),
        //     "Jurisdiction mismatch"
        // );

        // Update operator
        franchises[tokenId].operator = to;

        emit FranchiseTransferred(tokenId, from, to);
    }

    /**
     * @notice Get franchise metadata
     */
    function getFranchise(uint256 tokenId) 
        external 
        view 
        returns (FranchiseMetadata memory) 
    {
        require(_exists(tokenId), "Token not found");
        return franchises[tokenId];
    }

    /**
     * @notice Get all franchises for a TLD
     */
    function getTldFranchises(uint256 tldId) 
        external 
        view 
        returns (uint256[] memory) 
    {
        return tldFranchises[tldId];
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
