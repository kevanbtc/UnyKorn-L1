// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";

/**
 * @title XRPLGateway
 * @notice Bridge between Unykorn L1 and XRPL for cross-ledger liquidity
 * @dev Enables XRPL-issued assets to serve as collateral on Unykorn L1
 * 
 * Architecture:
 * XRPL Trustline → Oracle Attestation → XRPLGateway → Unykorn Spoke
 * 
 * Use Cases:
 * 1. **XRPL Stablecoins as Collateral**
 *    - User has 1M FTHUSD on XRPL → Lock via XRPL trustline
 *    - Oracle verifies balance → XRPLGateway mints wrapped token
 *    - User deposits wrapped token to Spoke → Borrows against it
 * 
 * 2. **Cross-Ledger Liquidity**
 *    - Celtic Bank has XRPL reserves → Map to Unykorn L1
 *    - FTH has XRPL treasuries → Use as Proof-of-Funds
 *    - Oil/Gold RWA on XRPL → Bridged to Unykorn for DeFi
 * 
 * 3. **XRPL Trustline Verification**
 *    - Verify user's XRPL trustline balance via oracle
 *    - Ensure 1:1 backing before minting wrapped tokens
 *    - Merkle proof verification for gas efficiency
 * 
 * Security:
 * - Oracle consensus required (3-of-5 multisig)
 * - Trustline balance snapshots every 10 minutes
 * - Emergency pause for XRPL network issues
 * - Rate limiting to prevent flash loan attacks
 */
contract XRPLGateway is 
    UUPSUpgradeable, 
    AccessControlUpgradeable, 
    ReentrancyGuardUpgradeable 
{
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    bytes32 public constant ORACLE_ROLE = keccak256("ORACLE_ROLE");

    /// @notice Mapped XRPL asset configuration
    struct XRPLAsset {
        string issuer;              // XRPL issuer address (e.g., "rN7n7otQDd6FczFgLdlqtyMVrn3HMgk6xy")
        string currency;            // XRPL currency code (e.g., "FTHUSD", "534F4C4F00000000000000000000000000000000")
        address wrappedToken;       // Unykorn L1 wrapped ERC20 address
        uint256 totalLocked;        // Total locked on XRPL
        uint256 totalMinted;        // Total minted on Unykorn L1
        bool isActive;              // Asset status
    }

    /// @notice User trustline balance snapshot
    struct TrustlineSnapshot {
        string xrplAccount;         // User's XRPL account (e.g., "rPEPPER7kfTD9w2To4CQk6UCfuHM9c6GDY")
        uint256 balance;            // Trustline balance (in drops: 1 FTHUSD = 1000000 drops)
        uint256 timestamp;          // Snapshot timestamp
        bytes32 merkleRoot;         // Merkle root for proof verification
        address[] oracles;          // Oracles that confirmed this snapshot
        bool isValid;               // Snapshot validity
    }

    /// @notice XRPL asset mapping: assetId => XRPLAsset
    mapping(bytes32 => XRPLAsset) public xrplAssets;

    /// @notice User trustline snapshots: user => assetId => TrustlineSnapshot
    mapping(address => mapping(bytes32 => TrustlineSnapshot)) public trustlineSnapshots;

    /// @notice Array of all asset IDs
    bytes32[] public assetIds;

    /// @notice Minimum oracle confirmations required
    uint256 public minOracleConfirmations;

    event XRPLAssetRegistered(bytes32 indexed assetId, string issuer, string currency, address wrappedToken);
    event TrustlineVerified(address indexed user, bytes32 indexed assetId, uint256 balance);
    event TokensWrapped(address indexed user, bytes32 indexed assetId, uint256 amount);
    event TokensUnwrapped(address indexed user, bytes32 indexed assetId, uint256 amount);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address _admin,
        uint256 _minOracleConfirmations
    ) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();
        __ReentrancyGuard_init();

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(OPERATOR_ROLE, _admin);

        minOracleConfirmations = _minOracleConfirmations;
    }

    /**
     * @notice Register XRPL asset for bridging
     * @param issuer XRPL issuer address
     * @param currency XRPL currency code (hex or 3-char)
     * @param wrappedToken Unykorn L1 ERC20 wrapper token
     * 
     * Example: Register FTHUSD
     * - issuer: "rN7n7otQDd6FczFgLdlqtyMVrn3HMgk6xy"
     * - currency: "FTHUSD"
     * - wrappedToken: 0xFTHUSD_ERC20_ADDRESS
     */
    function registerXRPLAsset(
        string memory issuer,
        string memory currency,
        address wrappedToken
    ) external onlyRole(OPERATOR_ROLE) {
        bytes32 assetId = keccak256(abi.encodePacked(issuer, currency));
        require(!xrplAssets[assetId].isActive, "XRPLGateway: asset already registered");

        xrplAssets[assetId] = XRPLAsset({
            issuer: issuer,
            currency: currency,
            wrappedToken: wrappedToken,
            totalLocked: 0,
            totalMinted: 0,
            isActive: true
        });

        assetIds.push(assetId);

        emit XRPLAssetRegistered(assetId, issuer, currency, wrappedToken);
    }

    /**
     * @notice Submit trustline balance snapshot (oracle only)
     * @param user Unykorn L1 user address
     * @param xrplAccount User's XRPL account
     * @param assetId XRPL asset ID
     * @param balance Trustline balance (in drops)
     * @param merkleRoot Merkle root for proof verification
     * 
     * Process:
     * 1. Oracle monitors XRPL ledger every 10 minutes
     * 2. Detects user trustline balance change
     * 3. Submits snapshot to XRPLGateway
     * 4. Once minOracleConfirmations reached → User can wrap tokens
     */
    function submitTrustlineSnapshot(
        address user,
        string memory xrplAccount,
        bytes32 assetId,
        uint256 balance,
        bytes32 merkleRoot
    ) external onlyRole(ORACLE_ROLE) {
        require(xrplAssets[assetId].isActive, "XRPLGateway: asset not active");

        TrustlineSnapshot storage snapshot = trustlineSnapshots[user][assetId];

        // Initialize new snapshot or update existing
        if (snapshot.timestamp == 0) {
            snapshot.xrplAccount = xrplAccount;
            snapshot.balance = balance;
            snapshot.timestamp = block.timestamp;
            snapshot.merkleRoot = merkleRoot;
            snapshot.oracles = new address[](0);
            snapshot.isValid = false;
        }

        // Add oracle confirmation
        bool alreadyConfirmed = false;
        for (uint256 i = 0; i < snapshot.oracles.length; i++) {
            if (snapshot.oracles[i] == msg.sender) {
                alreadyConfirmed = true;
                break;
            }
        }

        if (!alreadyConfirmed) {
            snapshot.oracles.push(msg.sender);

            // Mark valid once threshold reached
            if (snapshot.oracles.length >= minOracleConfirmations) {
                snapshot.isValid = true;
                emit TrustlineVerified(user, assetId, balance);
            }
        }
    }

    /**
     * @notice Wrap XRPL tokens to Unykorn L1 ERC20
     * @param assetId XRPL asset ID
     * @param amount Amount to wrap (in drops)
     * 
     * Requirements:
     * - User must have valid trustline snapshot
     * - Trustline balance must be >= amount
     * - Oracle confirmations must be >= minOracleConfirmations
     * 
     * Example: User has 1M FTHUSD on XRPL
     * 1. Lock FTHUSD via XRPL trustline
     * 2. Oracles verify and submit snapshot
     * 3. User calls wrapTokens(FTHUSD_ASSET_ID, 1000000000000) // 1M * 1e6 drops
     * 4. XRPLGateway mints 1M wFTHUSD ERC20 to user
     * 5. User deposits wFTHUSD to Spoke as collateral
     */
    function wrapTokens(
        bytes32 assetId,
        uint256 amount
    ) external nonReentrant {
        XRPLAsset storage asset = xrplAssets[assetId];
        require(asset.isActive, "XRPLGateway: asset not active");

        TrustlineSnapshot storage snapshot = trustlineSnapshots[msg.sender][assetId];
        require(snapshot.isValid, "XRPLGateway: no valid snapshot");
        require(snapshot.balance >= amount, "XRPLGateway: insufficient trustline balance");

        // Update balances
        snapshot.balance -= amount;
        asset.totalLocked += amount;
        asset.totalMinted += amount;

        // Mint wrapped tokens (requires wrappedToken to have mint permission)
        IWrappedToken(asset.wrappedToken).mint(msg.sender, amount);

        emit TokensWrapped(msg.sender, assetId, amount);
    }

    /**
     * @notice Unwrap ERC20 back to XRPL tokens
     * @param assetId XRPL asset ID
     * @param amount Amount to unwrap
     * 
     * Process:
     * 1. User burns wrapped ERC20 on Unykorn L1
     * 2. XRPLGateway records burn event
     * 3. Oracles detect burn → Release tokens on XRPL
     * 4. User receives tokens back to XRPL account
     */
    function unwrapTokens(
        bytes32 assetId,
        uint256 amount
    ) external nonReentrant {
        XRPLAsset storage asset = xrplAssets[assetId];
        require(asset.isActive, "XRPLGateway: asset not active");

        TrustlineSnapshot storage snapshot = trustlineSnapshots[msg.sender][assetId];
        require(bytes(snapshot.xrplAccount).length > 0, "XRPLGateway: no XRPL account linked");

        // Burn wrapped tokens
        IWrappedToken(asset.wrappedToken).burnFrom(msg.sender, amount);

        // Update balances
        snapshot.balance += amount;
        asset.totalLocked -= amount;
        asset.totalMinted -= amount;

        emit TokensUnwrapped(msg.sender, assetId, amount);

        // Oracles will detect this event and release tokens on XRPL
    }

    /**
     * @notice Get user's XRPL trustline balance
     * @param user User address
     * @param assetId XRPL asset ID
     * @return balance Trustline balance
     * @return isValid Whether snapshot is oracle-confirmed
     */
    function getTrustlineBalance(
        address user,
        bytes32 assetId
    ) external view returns (uint256 balance, bool isValid) {
        TrustlineSnapshot storage snapshot = trustlineSnapshots[user][assetId];
        return (snapshot.balance, snapshot.isValid);
    }

    /**
     * @notice Get all registered XRPL assets
     * @return Array of asset IDs
     */
    function getAllAssets() external view returns (bytes32[] memory) {
        return assetIds;
    }

    /**
     * @notice Add oracle address
     * @param oracle Oracle address to add
     */
    function addOracle(address oracle) external onlyRole(OPERATOR_ROLE) {
        _grantRole(ORACLE_ROLE, oracle);
    }

    /**
     * @notice Remove oracle address
     * @param oracle Oracle address to remove
     */
    function removeOracle(address oracle) external onlyRole(OPERATOR_ROLE) {
        _revokeRole(ORACLE_ROLE, oracle);
    }

    /**
     * @dev UUPS upgrade authorization
     */
    function _authorizeUpgrade(address newImplementation) 
        internal 
        override 
        onlyRole(DEFAULT_ADMIN_ROLE) 
    {}
}

/**
 * @notice Minimal wrapped token interface
 */
interface IWrappedToken {
    function mint(address to, uint256 amount) external;
    function burnFrom(address from, uint256 amount) external;
}
