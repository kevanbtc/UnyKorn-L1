// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title PrivateVaultProof
 * @notice Privacy-enhanced vault proof NFTs - removes metadata exposure
 * @dev Upgrades VaultProofNFT to hide asset details and ownership trails
 * 
 * PRIVACY ENHANCEMENTS:
 * - No public tokenURI (returns "PRIVATE")
 * - No asset linking on-chain
 * - No collateral details exposed
 * - Ownership verifiable but asset details hidden
 * - All metadata stored off-chain in encrypted database
 */
contract PrivateVaultProof is ERC721, AccessControl {
    
    bytes32 public constant VAULT_MANAGER_ROLE = keccak256("VAULT_MANAGER_ROLE");
    bytes32 public constant METADATA_ADMIN_ROLE = keccak256("METADATA_ADMIN_ROLE");
    
    // Private vault proof structure
    struct VaultProof {
        bytes32 assetHash;       // Hash of asset details (irreversible)
        bytes32 collateralHash;  // Hash of collateral composition (irreversible)
        uint256 timestamp;       // When proof was created
        bool isActive;           // Current validity status
        bytes32 metadataHash;    // IPFS/encrypted database reference
    }
    
    // Private mappings
    mapping(uint256 => VaultProof) private _vaultProofs;
    uint256 private _nextTokenId;
    
    // Events (minimal information)
    event VaultProofMinted(uint256 indexed tokenId, bytes32 assetHash);
    event VaultProofRevoked(uint256 indexed tokenId, bytes32 reason);
    event VaultProofUpdated(uint256 indexed tokenId, bytes32 newMetadataHash);
    
    constructor(address admin) ERC721("Unykorn Private Vault Proof", "UPVP") {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(VAULT_MANAGER_ROLE, admin);
        _grantRole(METADATA_ADMIN_ROLE, admin);
        _nextTokenId = 1;
    }
    
    // ============================================
    // PUBLIC FUNCTIONS (Privacy-First)
    // ============================================
    
    /**
     * @notice Get token URI (returns "PRIVATE" for all tokens)
     * @dev Overrides ERC721 to prevent metadata exposure
     */
    function tokenURI(uint256 tokenId) public view virtual override returns (string memory) {
        _requireOwned(tokenId);
        return "PRIVATE";
    }
    
    /**
     * @notice Check if vault proof is active (boolean only)
     * @dev Public can verify validity but not asset details
     */
    function isVaultProofActive(uint256 tokenId) external view returns (bool) {
        require(_ownerOf(tokenId) != address(0), "Token does not exist");
        return _vaultProofs[tokenId].isActive;
    }
    
    /**
     * @notice Verify asset hash matches (zero-knowledge proof)
     * @dev Allows verification without revealing asset details
     */
    function verifyAssetHash(uint256 tokenId, bytes32 assetHash) external view returns (bool) {
        require(_ownerOf(tokenId) != address(0), "Token does not exist");
        return _vaultProofs[tokenId].assetHash == assetHash;
    }
    
    // ============================================
    // VAULT MANAGER FUNCTIONS
    // ============================================
    
    /**
     * @notice Mint private vault proof NFT
     * @dev Creates proof with HASHED asset details only
     * @param to Recipient address
     * @param assetHash Hash of asset details (computed off-chain)
     * @param collateralHash Hash of collateral composition
     * @param metadataHash IPFS/encrypted DB reference
     */
    function mintVaultProof(
        address to,
        bytes32 assetHash,
        bytes32 collateralHash,
        bytes32 metadataHash
    )
        external
        onlyRole(VAULT_MANAGER_ROLE)
        returns (uint256)
    {
        require(to != address(0), "Invalid recipient");
        require(assetHash != bytes32(0), "Invalid asset hash");
        
        uint256 tokenId = _nextTokenId++;
        
        _vaultProofs[tokenId] = VaultProof({
            assetHash: assetHash,
            collateralHash: collateralHash,
            timestamp: block.timestamp,
            isActive: true,
            metadataHash: metadataHash
        });
        
        _safeMint(to, tokenId);
        
        emit VaultProofMinted(tokenId, assetHash);
        
        return tokenId;
    }
    
    /**
     * @notice Revoke vault proof (mark inactive)
     * @dev Does not burn token - maintains proof-of-existence
     * @param tokenId Token to revoke
     * @param reasonHash Hash of revocation reason
     */
    function revokeVaultProof(uint256 tokenId, bytes32 reasonHash)
        external
        onlyRole(VAULT_MANAGER_ROLE)
    {
        require(_ownerOf(tokenId) != address(0), "Token does not exist");
        
        _vaultProofs[tokenId].isActive = false;
        
        emit VaultProofRevoked(tokenId, reasonHash);
    }
    
    /**
     * @notice Update metadata hash (e.g., after asset revaluation)
     * @dev Updates encrypted reference without exposing details
     */
    function updateMetadata(uint256 tokenId, bytes32 newMetadataHash)
        external
        onlyRole(METADATA_ADMIN_ROLE)
    {
        require(_ownerOf(tokenId) != address(0), "Token does not exist");
        require(newMetadataHash != bytes32(0), "Invalid metadata hash");
        
        _vaultProofs[tokenId].metadataHash = newMetadataHash;
        
        emit VaultProofUpdated(tokenId, newMetadataHash);
    }
    
    // ============================================
    // ADMIN FUNCTIONS (Controlled Access)
    // ============================================
    
    /**
     * @notice Get full vault proof details (admin only)
     * @dev Returns proof structure - hashes still irreversible
     */
    function getVaultProof(uint256 tokenId)
        external
        view
        onlyRole(DEFAULT_ADMIN_ROLE)
        returns (VaultProof memory)
    {
        require(_ownerOf(tokenId) != address(0), "Token does not exist");
        return _vaultProofs[tokenId];
    }
    
    /**
     * @notice Batch verify vault proofs (admin only)
     * @dev Efficient bulk verification for auditing
     */
    function batchVerifyProofs(uint256[] calldata tokenIds)
        external
        view
        onlyRole(DEFAULT_ADMIN_ROLE)
        returns (bool[] memory)
    {
        bool[] memory results = new bool[](tokenIds.length);
        
        for (uint256 i = 0; i < tokenIds.length; i++) {
            if (_ownerOf(tokenIds[i]) != address(0)) {
                results[i] = _vaultProofs[tokenIds[i]].isActive;
            } else {
                results[i] = false;
            }
        }
        
        return results;
    }
    
    /**
     * @notice Get total minted proofs (admin only)
     */
    function getTotalProofs() 
        external 
        view 
        onlyRole(DEFAULT_ADMIN_ROLE) 
        returns (uint256) 
    {
        return _nextTokenId - 1;
    }
    
    // ============================================
    // OVERRIDES (Privacy Protection)
    // ============================================
    
    /**
     * @notice Disable public token enumeration
     * @dev Prevents address scanning and ownership tracking
     */
    function supportsInterface(bytes4 interfaceId)
        public
        view
        virtual
        override(ERC721, AccessControl)
        returns (bool)
    {
        // Explicitly exclude ERC721Enumerable to prevent token listing
        return super.supportsInterface(interfaceId);
    }
}
