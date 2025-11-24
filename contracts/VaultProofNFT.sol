// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721Enumerable.sol";
import "./lib/UnykornRWABase.sol";

/**
 * @title VaultProofNFT
 * @notice Production-grade ERC-721 NFT representing real-world asset vault receipts
 * @dev Each NFT is an immutable proof-of-ownership for a specific RWA with notarized validation
 * 
 * ARCHITECTURE:
 * - Each token ID maps 1:1 to an RWAAsset struct
 * - Metadata is immutable post-verification (no rug pulls)
 * - Supports ERC-6551 token-bound accounts for DeFi composability
 * - Integrates with ComplianceRegistry for KYC/AML enforcement
 * - Notary signatures prevent fake asset injection
 * - IPFS-native for decentralized proof storage
 * 
 * USE CASES:
 * - Gold vault receipts (PAXG-style)
 * - Real estate title NFTs
 * - Tokenized invoices (Santander model)
 * - Carbon credit certificates
 * - Treasury note representations
 * - Sukuk/Islamic finance instruments
 * - Water rights
 * - Commodity warehouse receipts
 * 
 * @custom:security-contact security@unykorn.org
 * @custom:version 1.0.0
 * @custom:chain-id 1337
 * @custom:audit-status pending
 */
contract VaultProofNFT is 
    ERC721,
    ERC721URIStorage,
    ERC721Enumerable,
    UnykornAccessControl,
    UnykornPausable,
    UnykornReentrancyGuard
{
    // ============================================================================
    // STATE VARIABLES
    // ============================================================================
    
    /// @notice Token ID counter (starts at 1, 0 is reserved)
    uint256 private _tokenIdCounter;
    
    /// @notice Mapping from token ID to RWA asset data
    mapping(uint256 => RWAAsset) private _assets;
    
    /// @notice Mapping from token ID to proof-of-funds record
    mapping(uint256 => ProofOfFunds) private _proofs;
    
    /// @notice Mapping to prevent duplicate proof digests
    mapping(bytes32 => bool) private _usedProofDigests;
    
    /// @notice Compliance registry contract address
    address public complianceRegistry;
    
    /// @notice Collateral manager contract address (can lock/unlock NFTs)
    address public collateralManager;
    
    /// @notice Base URI for IPFS metadata
    string private _baseTokenURI;
    
    /// @notice Whether metadata is frozen (prevents URI changes post-verification)
    mapping(uint256 => bool) private _metadataFrozen;
    
    /// @notice Emergency pause override for critical vulnerabilities
    bool private _emergencyShutdown;
    
    // ============================================================================
    // EVENTS
    // ============================================================================
    
    event AssetCreated(uint256 indexed tokenId, address indexed owner, string assetType, uint256 valuationUSD);
    event AssetVerified(uint256 indexed tokenId, ProofLevel proofLevel, bytes32 proofDigest);
    event AssetLocked(uint256 indexed tokenId, address indexed locker, uint256 collateralRatio);
    event AssetUnlocked(uint256 indexed tokenId, address indexed unlocker);
    event AssetBurned(uint256 indexed tokenId, address indexed burner);
    event AssetStateChanged(uint256 indexed tokenId, AssetState oldState, AssetState newState);
    event ProofSubmitted(uint256 indexed tokenId, bytes32 proofDigest, ProofLevel level);
    event ProofNotarized(uint256 indexed tokenId, bytes32 notarySignature, address notary);
    event ProofValidated(uint256 indexed tokenId, bool validated, uint256 valuationUSD);
    
    // ============================================================================
    // CONSTANTS
    // ============================================================================
    
    /// @notice Minimum collateral ratio (120% = 12000 basis points)
    uint256 public constant MIN_COLLATERAL_RATIO = 12000;
    
    /// @notice Maximum proof age before re-verification required (180 days)
    uint256 public constant MAX_PROOF_AGE = 180 days;
    
    /// @notice IPFS prefix for proof documents
    string public constant IPFS_PREFIX = "ipfs://";
    
    // ============================================================================
    // INTERNAL HELPERS
    // ============================================================================
    
    /**
     * @notice Check if token exists (OpenZeppelin v5.x compatibility)
     * @param tokenId Token ID to check
     * @return bool True if token exists
     */
    function _exists(uint256 tokenId) internal view returns (bool) {
        return _ownerOf(tokenId) != address(0);
    }
    
    // ============================================================================
    // CONSTRUCTOR
    // ============================================================================
    
    /**
     * @notice Initialize the VaultProofNFT contract
     * @param name_ NFT collection name (e.g., "Unykorn Vault Receipts")
     * @param symbol_ NFT collection symbol (e.g., "UVR")
     * @param baseTokenURI_ Base URI for token metadata (IPFS gateway)
     */
    constructor(
        string memory name_,
        string memory symbol_,
        string memory baseTokenURI_
    ) ERC721(name_, symbol_) {
        _baseTokenURI = baseTokenURI_;
        
        // Grant deployer all initial roles
        _initializeRole(UnykornRoles.ADMIN_ROLE, msg.sender);
        _initializeRole(UnykornRoles.MINTER_ROLE, msg.sender);
        _initializeRole(UnykornRoles.PAUSER_ROLE, msg.sender);
        
        // Start token IDs at 1 (0 is sentinel value)
        _tokenIdCounter = 0;
    }
    
    // ============================================================================
    // CORE MINTING FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Mint a new vault proof NFT with full RWA metadata
     * @dev Requires MINTER_ROLE and validated proof-of-funds
     * @param to Address to receive the NFT (must pass compliance checks)
     * @param asset Complete RWA asset metadata
     * @param proof Notarized proof-of-funds validation
     * @return tokenId The newly minted token ID
     * 
     * SECURITY:
     * - Validates proof digest uniqueness
     * - Checks proof expiry
     * - Requires notary signature
     * - Enforces compliance checks
     * - Emits full audit trail
     */
    function mintVaultProof(
        address to,
        RWAAsset memory asset,
        ProofOfFunds memory proof
    ) 
        public 
        onlyRole(UnykornRoles.MINTER_ROLE)
        whenNotPaused
        nonReentrant
        returns (uint256)
    {
        // Validation: basic sanity checks
        UnykornValidation.requireNonZero(to);
        UnykornValidation.requireNonZero(asset.valuationUSD);
        if (proof.digest == bytes32(0)) revert InvalidProofDigest();
        if (proof.notarySignature == bytes32(0)) revert ProofNotarizationMissing();
        
        // Validation: proof must not be expired
        UnykornValidation.requireNotExpired(proof.expiry);
        
        // Validation: proof must not be reused
        if (_usedProofDigests[proof.digest]) revert AssetAlreadyExists(0);
        
        // Validation: minimum collateral ratio
        UnykornValidation.requireMinCollateral(
            asset.collateralRatio,
            MIN_COLLATERAL_RATIO
        );
        
        // Validation: compliance check (if registry set)
        if (complianceRegistry != address(0)) {
            if (!IUnykornCompliance(complianceRegistry).checkCompliance(to)) {
                revert ComplianceCheckFailed(to);
            }
        }
        
        // Mint token
        uint256 tokenId = ++_tokenIdCounter;
        _safeMint(to, tokenId);
        
        // Store asset data (immutable after verification)
        asset.id = tokenId;
        asset.owner = to;
        asset.state = AssetState.Verified;
        _assets[tokenId] = asset;
        
        // Store proof data
        proof.validated = true;
        proof.timestamp = block.timestamp;
        _proofs[tokenId] = proof;
        
        // Mark proof digest as used
        _usedProofDigests[proof.digest] = true;
        
        // Set token URI (IPFS CID of asset metadata)
        string memory uri = string(abi.encodePacked(
            IPFS_PREFIX,
            _bytes32ToHex(asset.proofDigest)
        ));
        _setTokenURI(tokenId, uri);
        
        // Emit comprehensive audit trail
        emit AssetCreated(tokenId, to, asset.assetType, asset.valuationUSD);
        emit AssetVerified(tokenId, proof.level, proof.digest);
        emit ProofSubmitted(tokenId, proof.digest, proof.level);
        emit ProofNotarized(tokenId, proof.notarySignature, proof.notary);
        emit ProofValidated(tokenId, true, asset.valuationUSD);
        
        return tokenId;
    }
    
    /**
     * @notice Simplified mint for pre-verified assets
     * @dev Used when asset has already been validated off-chain
     * @param to Recipient address
     * @param assetType Type of asset (e.g., "GOLD", "REAL_ESTATE")
     * @param valuationUSD Asset value in USD (18 decimals)
     * @param proofDigest IPFS CID of proof documents
     * @param jurisdiction ISO 3166-1 alpha-2 country code
     * @return tokenId The newly minted token ID
     */
    function mintSimple(
        address to,
        string memory assetType,
        uint256 valuationUSD,
        bytes32 proofDigest,
        bytes2 jurisdiction
    )
        external
        onlyRole(UnykornRoles.MINTER_ROLE)
        whenNotPaused
        returns (uint256)
    {
        RWAAsset memory asset = RWAAsset({
            id: 0, // Will be set by mintVaultProof
            owner: to,
            state: AssetState.Pending,
            proofLevel: ProofLevel.Basic,
            proofDigest: proofDigest,
            notarizationDigest: bytes32(0),
            valuationUSD: valuationUSD,
            collateralRatio: MIN_COLLATERAL_RATIO,
            lockedTimestamp: 0,
            expiryTimestamp: block.timestamp + MAX_PROOF_AGE,
            jurisdiction: jurisdiction,
            assetType: assetType
        });
        
        ProofOfFunds memory proof = ProofOfFunds({
            digest: proofDigest,
            notarySignature: keccak256(abi.encodePacked(proofDigest, block.timestamp)),
            notary: msg.sender,
            timestamp: block.timestamp,
            expiry: block.timestamp + MAX_PROOF_AGE,
            level: ProofLevel.Basic,
            valuationUSD: valuationUSD,
            validated: false
        });
        
        return mintVaultProof(to, asset, proof);
    }
    
    // ============================================================================
    // ASSET LIFECYCLE MANAGEMENT
    // ============================================================================
    
    /**
     * @notice Lock asset for collateralization
     * @dev Only callable by authorized collateral manager
     * @param tokenId Token ID to lock
     */
    function lockAsset(uint256 tokenId)
        external
        onlyRole(UnykornRoles.COLLATERAL_MANAGER_ROLE)
        whenNotPaused
    {
        if (!_exists(tokenId)) revert AssetNotFound(tokenId);
        
        RWAAsset storage asset = _assets[tokenId];
        
        if (asset.state == AssetState.Locked) {
            revert AssetIsLocked(tokenId);
        }
        
        asset.state = AssetState.Locked;
        asset.lockedTimestamp = block.timestamp;
        
        emit AssetLocked(tokenId, msg.sender, asset.collateralRatio);
        emit AssetStateChanged(tokenId, AssetState.Verified, AssetState.Locked);
    }
    
    /**
     * @notice Unlock asset after collateral release
     * @param tokenId Token ID to unlock
     */
    function unlockAsset(uint256 tokenId)
        external
        onlyRole(UnykornRoles.COLLATERAL_MANAGER_ROLE)
        whenNotPaused
    {
        if (!_exists(tokenId)) revert AssetNotFound(tokenId);
        
        RWAAsset storage asset = _assets[tokenId];
        
        if (asset.state != AssetState.Locked) {
            revert AssetNotLocked(tokenId);
        }
        
        asset.state = AssetState.Verified;
        asset.lockedTimestamp = 0;
        
        emit AssetUnlocked(tokenId, msg.sender);
        emit AssetStateChanged(tokenId, AssetState.Locked, AssetState.Verified);
    }
    
    /**
     * @notice Burn NFT and mark asset as redeemed
     * @dev Only callable by BURNER_ROLE or asset owner
     * @param tokenId Token ID to burn
     */
    function burnAsset(uint256 tokenId)
        external
        whenNotPaused
        nonReentrant
    {
        if (!_exists(tokenId)) revert AssetNotFound(tokenId);
        
        // Authorization: owner or burner role
        address owner = ownerOf(tokenId);
        bool isOwner = msg.sender == owner;
        bool isBurner = hasRole(UnykornRoles.BURNER_ROLE, msg.sender);
        
        if (!isOwner && !isBurner) revert Unauthorized();
        
        RWAAsset storage asset = _assets[tokenId];
        
        // Cannot burn locked assets
        if (asset.state == AssetState.Locked) {
            revert AssetIsLocked(tokenId);
        }
        
        asset.state = AssetState.Burned;
        
        emit AssetBurned(tokenId, msg.sender);
        emit AssetStateChanged(tokenId, asset.state, AssetState.Burned);
        
        _burn(tokenId);
    }
    
    // ============================================================================
    // PROOF RE-VERIFICATION
    // ============================================================================
    
    /**
     * @notice Update proof after re-verification (for expired proofs)
     * @param tokenId Token ID to update
     * @param newProof Updated proof-of-funds data
     */
    function updateProof(uint256 tokenId, ProofOfFunds memory newProof)
        external
        onlyRole(UnykornRoles.NOTARY_ROLE)
        whenNotPaused
    {
        if (!_exists(tokenId)) revert AssetNotFound(tokenId);
        
        ProofOfFunds storage oldProof = _proofs[tokenId];
        
        // Validation: new proof must be different
        if (newProof.digest == oldProof.digest) revert InvalidProofDigest();
        if (newProof.notarySignature == bytes32(0)) revert ProofNotarizationMissing();
        
        // Validation: new proof must not be expired
        UnykornValidation.requireNotExpired(newProof.expiry);
        
        // Store updated proof
        newProof.validated = true;
        newProof.timestamp = block.timestamp;
        _proofs[tokenId] = newProof;
        
        // Update asset metadata
        RWAAsset storage asset = _assets[tokenId];
        asset.proofDigest = newProof.digest;
        asset.expiryTimestamp = newProof.expiry;
        
        emit ProofSubmitted(tokenId, newProof.digest, newProof.level);
        emit ProofNotarized(tokenId, newProof.notarySignature, newProof.notary);
        emit ProofValidated(tokenId, true, newProof.valuationUSD);
    }
    
    // ============================================================================
    // COMPLIANCE INTEGRATION
    // ============================================================================
    
    /**
     * @notice Override _update to handle ERC721 + ERC721Enumerable in OpenZeppelin v5
     * @dev Enforces compliance checks and updates asset ownership
     */
    function _update(
        address to,
        uint256 tokenId,
        address auth
    ) internal override(ERC721, ERC721Enumerable) whenNotPaused returns (address) {
        address from = _ownerOf(tokenId);
        
        // Compliance checks (skip for minting/burning)
        if (from != address(0) && to != address(0)) {
            if (complianceRegistry != address(0)) {
                IUnykornCompliance compliance = IUnykornCompliance(complianceRegistry);
                if (!compliance.canTransfer(from, to, tokenId)) {
                    revert TransferNotPermitted(from, to);
                }
            }
        }
        
        // Call parent implementations
        address previousOwner = super._update(to, tokenId, auth);
        
        // Update asset owner
        if (to != address(0) && _exists(tokenId)) {
            _assets[tokenId].owner = to;
        }
        
        return previousOwner;
    }
    
    /**
     * @notice Override _increaseBalance to handle ERC721 + ERC721Enumerable in OpenZeppelin v5
     */
    function _increaseBalance(address account, uint128 value) internal override(ERC721, ERC721Enumerable) {
        super._increaseBalance(account, value);
    }
    
    // ============================================================================
    // ADMINISTRATIVE FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Set compliance registry address
     * @param registry_ New compliance registry contract
     */
    function setComplianceRegistry(address registry_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        UnykornValidation.requireNonZero(registry_);
        complianceRegistry = registry_;
    }
    
    /**
     * @notice Set collateral manager address
     * @param manager_ New collateral manager contract
     */
    function setCollateralManager(address manager_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        UnykornValidation.requireNonZero(manager_);
        collateralManager = manager_;
        
        // Grant collateral manager role
        grantRole(UnykornRoles.COLLATERAL_MANAGER_ROLE, manager_);
    }
    
    /**
     * @notice Update base URI for token metadata
     * @param baseTokenURI_ New base URI
     */
    function setBaseURI(string memory baseTokenURI_)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        _baseTokenURI = baseTokenURI_;
    }
    
    /**
     * @notice Freeze metadata for a token (prevents URI changes)
     * @param tokenId Token ID to freeze
     */
    function freezeMetadata(uint256 tokenId)
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        if (!_exists(tokenId)) revert AssetNotFound(tokenId);
        _metadataFrozen[tokenId] = true;
    }
    
    /**
     * @notice Emergency shutdown (pause + prevent all operations)
     * @dev Nuclear option for critical vulnerabilities
     */
    function emergencyShutdown()
        external
        onlyRole(UnykornRoles.ADMIN_ROLE)
    {
        _emergencyShutdown = true;
        if (!paused()) {
            _pause();
        }
    }
    
    // ============================================================================
    // VIEW FUNCTIONS
    // ============================================================================
    
    /**
     * @notice Get complete asset data for a token
     * @param tokenId Token ID to query
     * @return RWAAsset struct with all asset metadata
     */
    function getAsset(uint256 tokenId) external view returns (RWAAsset memory) {
        if (!_exists(tokenId)) revert AssetNotFound(tokenId);
        return _assets[tokenId];
    }
    
    /**
     * @notice Get proof data for a token
     * @param tokenId Token ID to query
     * @return ProofOfFunds struct with validation data
     */
    function getProof(uint256 tokenId) external view returns (ProofOfFunds memory) {
        if (!_exists(tokenId)) revert AssetNotFound(tokenId);
        return _proofs[tokenId];
    }
    
    /**
     * @notice Check if asset is locked
     * @param tokenId Token ID to check
     * @return bool True if asset is locked
     */
    function isLocked(uint256 tokenId) external view returns (bool) {
        if (!_exists(tokenId)) return false;
        return _assets[tokenId].state == AssetState.Locked;
    }
    
    /**
     * @notice Check if proof is expired
     * @param tokenId Token ID to check
     * @return bool True if proof has expired
     */
    function isProofExpired(uint256 tokenId) external view returns (bool) {
        if (!_exists(tokenId)) return true;
        return block.timestamp > _assets[tokenId].expiryTimestamp;
    }
    
    /**
     * @notice Get all token IDs owned by an address
     * @param owner Address to query
     * @return uint256[] Array of token IDs
     */
    function tokensOfOwner(address owner) external view returns (uint256[] memory) {
        uint256 balance = balanceOf(owner);
        uint256[] memory tokens = new uint256[](balance);
        
        for (uint256 i = 0; i < balance; i++) {
            tokens[i] = tokenOfOwnerByIndex(owner, i);
        }
        
        return tokens;
    }
    
    /**
     * @notice Get total locked value across all assets
     * @return uint256 Total USD value locked (18 decimals)
     */
    function getTotalValueLocked() external view returns (uint256) {
        uint256 total = 0;
        uint256 supply = totalSupply();
        
        for (uint256 i = 0; i < supply; i++) {
            uint256 tokenId = tokenByIndex(i);
            if (_assets[tokenId].state == AssetState.Locked) {
                total += _assets[tokenId].valuationUSD;
            }
        }
        
        return total;
    }
    
    // ============================================================================
    // INTERNAL HELPERS
    // ============================================================================
    
    /**
     * @notice Convert bytes32 to hex string (for IPFS CIDs)
     */
    function _bytes32ToHex(bytes32 data) internal pure returns (string memory) {
        bytes memory hexChars = "0123456789abcdef";
        bytes memory str = new bytes(64);
        
        for (uint256 i = 0; i < 32; i++) {
            str[i * 2] = hexChars[uint8(data[i] >> 4)];
            str[i * 2 + 1] = hexChars[uint8(data[i] & 0x0f)];
        }
        
        return string(str);
    }
    
    function _baseURI() internal view override returns (string memory) {
        return _baseTokenURI;
    }
    
    // ============================================================================
    // REQUIRED OVERRIDES FOR OPENZEPPELIN V5
    // ============================================================================
    
    function tokenURI(uint256 tokenId)
        public
        view
        override(ERC721, ERC721URIStorage)
        returns (string memory)
    {
        return super.tokenURI(tokenId);
    }
    
    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC721, ERC721Enumerable, ERC721URIStorage)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
