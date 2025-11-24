// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155URIStorage.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

interface IComplianceRegistry {
    function isKYCVerified(address account) external view returns (bool);
}

/**
 * @title SubPassNFT
 * @notice ERC-1155 subscription/access passes under franchises
 * @dev Represents membership tiers, campaign access, web3 subs
 */
contract SubPassNFT is ERC1155URIStorage, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant COMPLIANCE_ROLE = keccak256("COMPLIANCE_ROLE");

    address public systemConfig;
    address public complianceRegistry;

    enum PassTier {
        Fan,        // Low barrier, large supply
        Brand,      // Medium tier, campaign access
        Talent,     // High tier, KYC required
        Operator    // Internal operators
    }

    struct PassMetadata {
        uint256 tldId;              // Parent TLD
        uint256 franchiseId;        // Parent franchise (0 = TLD-level)
        PassTier tier;
        uint256 price;              // Mint price in UnyUSD
        uint256 duration;           // Subscription duration (seconds)
        uint256 maxSupply;          // Scarcity limit
        uint256 currentSupply;      // Current minted
        bool active;                // Can mint new passes
        bool requiresKYC;           // KYC gate
        string description;
    }

    struct PassInstance {
        uint256 passId;
        address holder;
        uint256 mintedAt;
        uint256 expiresAt;
        bool revoked;
    }

    // Pass ID => Pass metadata
    mapping(uint256 => PassMetadata) public passes;

    // Pass ID => Holder => Pass instance
    mapping(uint256 => mapping(address => PassInstance)) public passInstances;

    // TLD ID => Pass IDs
    mapping(uint256 => uint256[]) public tldPasses;

    uint256 public totalPassTypes;

    event PassTypeCreated(
        uint256 indexed passId,
        uint256 indexed tldId,
        uint256 franchiseId,
        PassTier tier,
        uint256 maxSupply
    );

    event PassMinted(
        uint256 indexed passId,
        address indexed holder,
        uint256 expiresAt
    );

    event PassRevoked(
        uint256 indexed passId,
        address indexed holder,
        string reason
    );

    event PassRenewed(
        uint256 indexed passId,
        address indexed holder,
        uint256 newExpiresAt
    );

    constructor(
        address _systemConfig,
        address _complianceRegistry
    ) ERC1155("https://unykorn.org/api/subpass/{id}.json") {
        require(_systemConfig != address(0), "Invalid system config");
        require(_complianceRegistry != address(0), "Invalid compliance");

        systemConfig = _systemConfig;
        complianceRegistry = _complianceRegistry;

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
        _grantRole(COMPLIANCE_ROLE, msg.sender);
    }

    /**
     * @notice Create a new pass type
     */
    function createPassType(
        uint256 tldId,
        uint256 franchiseId,
        PassTier tier,
        uint256 price,
        uint256 duration,
        uint256 maxSupply,
        bool requiresKYC,
        string memory description,
        string memory uri
    ) external onlyRole(MINTER_ROLE) returns (uint256 passId) {
        passId = ++totalPassTypes;

        passes[passId] = PassMetadata({
            tldId: tldId,
            franchiseId: franchiseId,
            tier: tier,
            price: price,
            duration: duration,
            maxSupply: maxSupply,
            currentSupply: 0,
            active: true,
            requiresKYC: requiresKYC,
            description: description
        });

        _setURI(passId, uri);
        tldPasses[tldId].push(passId);

        emit PassTypeCreated(passId, tldId, franchiseId, tier, maxSupply);
    }

    /**
     * @notice Mint a subscription pass
     */
    function mintPass(
        uint256 passId,
        address to
    ) external onlyRole(MINTER_ROLE) {
        PassMetadata storage pass = passes[passId];
        require(pass.active, "Pass type not active");
        require(pass.currentSupply < pass.maxSupply, "Max supply reached");

        if (pass.requiresKYC) {
            require(
                IComplianceRegistry(complianceRegistry).isKYCVerified(to),
                "KYC required"
            );
        }

        uint256 expiresAt = block.timestamp + pass.duration;

        passInstances[passId][to] = PassInstance({
            passId: passId,
            holder: to,
            mintedAt: block.timestamp,
            expiresAt: expiresAt,
            revoked: false
        });

        pass.currentSupply++;

        _mint(to, passId, 1, "");

        emit PassMinted(passId, to, expiresAt);
    }

    /**
     * @notice Renew a subscription pass
     */
    function renewPass(uint256 passId, address holder) 
        external 
        onlyRole(MINTER_ROLE) 
    {
        PassInstance storage instance = passInstances[passId][holder];
        require(instance.holder == holder, "Pass not found");
        require(!instance.revoked, "Pass revoked");

        PassMetadata memory pass = passes[passId];
        uint256 newExpiresAt = block.timestamp + pass.duration;

        instance.expiresAt = newExpiresAt;

        emit PassRenewed(passId, holder, newExpiresAt);
    }

    /**
     * @notice Revoke a pass (compliance or terms violation)
     */
    function revokePass(
        uint256 passId,
        address holder,
        string memory reason
    ) external onlyRole(COMPLIANCE_ROLE) {
        PassInstance storage instance = passInstances[passId][holder];
        require(instance.holder == holder, "Pass not found");

        instance.revoked = true;

        _burn(holder, passId, 1);

        emit PassRevoked(passId, holder, reason);
    }

    /**
     * @notice Check if pass is active and valid
     */
    function isPassValid(uint256 passId, address holder) 
        external 
        view 
        returns (bool) 
    {
        PassInstance memory instance = passInstances[passId][holder];
        
        if (instance.holder != holder) return false;
        if (instance.revoked) return false;
        if (block.timestamp > instance.expiresAt) return false;

        return balanceOf(holder, passId) > 0;
    }

    /**
     * @notice Get pass instance details
     */
    function getPassInstance(uint256 passId, address holder) 
        external 
        view 
        returns (PassInstance memory) 
    {
        return passInstances[passId][holder];
    }

    /**
     * @notice Get pass metadata
     */
    function getPassMetadata(uint256 passId) 
        external 
        view 
        returns (PassMetadata memory) 
    {
        require(passId > 0 && passId <= totalPassTypes, "Invalid pass ID");
        return passes[passId];
    }

    /**
     * @notice Get all pass types for a TLD
     */
    function getTldPasses(uint256 tldId) 
        external 
        view 
        returns (uint256[] memory) 
    {
        return tldPasses[tldId];
    }

    /**
     * @notice Get pass stats (for rarity display)
     */
    function getPassStats(uint256 passId) 
        external 
        view 
        returns (
            uint256 current,
            uint256 max,
            uint256 available,
            bool canMint
        ) 
    {
        require(passId > 0 && passId <= totalPassTypes, "Invalid pass ID");
        PassMetadata memory pass = passes[passId];
        
        current = pass.currentSupply;
        max = pass.maxSupply;
        available = max > current ? max - current : 0;
        canMint = pass.active && available > 0;
    }

    /**
     * @notice Override transfers to enforce expiry
     */
    function _beforeTokenTransfer(
        address operator,
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory amounts,
        bytes memory data
    ) internal virtual override {
        super._beforeTokenTransfer(operator, from, to, ids, amounts, data);

        // Allow minting and burning
        if (from == address(0) || to == address(0)) {
            return;
        }

        // Check each pass being transferred
        for (uint256 i = 0; i < ids.length; i++) {
            uint256 passId = ids[i];
            PassInstance memory instance = passInstances[passId][from];

            require(!instance.revoked, "Pass revoked");
            require(block.timestamp <= instance.expiresAt, "Pass expired");

            // Update holder in instance
            passInstances[passId][to] = PassInstance({
                passId: passId,
                holder: to,
                mintedAt: instance.mintedAt,
                expiresAt: instance.expiresAt,
                revoked: false
            });

            delete passInstances[passId][from];
        }
    }

    /**
     * @notice Support interfaces
     */
    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC1155, AccessControl)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
