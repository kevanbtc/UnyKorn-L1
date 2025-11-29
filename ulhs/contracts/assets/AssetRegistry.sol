// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";

/**
 * @title AssetRegistry
 * @notice Global asset metadata and oracle configuration registry
 * @dev Central repository for all asset definitions in the Unykorn ecosystem
 * 
 * Architecture:
 * - Single source of truth for asset metadata (symbols, decimals, oracles)
 * - Used by Hubs, Spokes, and Reserves for asset validation
 * - Supports dynamic oracle switching for governance-controlled price feeds
 */
contract AssetRegistry is UUPSUpgradeable, AccessControlUpgradeable {
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");

    /// @notice Asset profile metadata
    struct AssetProfile {
        address assetAddress;           // ERC20 token address
        string symbol;                  // Asset symbol (e.g., "USDC", "GOLD", "OIL")
        string name;                    // Asset name (e.g., "USD Coin")
        uint8 decimals;                 // Token decimals
        address oracleAddress;          // Chainlink or custom oracle address
        uint256 volatilityIndex;        // Volatility score (0-10000, 10000 = very volatile)
        bool allowedInHubs;             // Can be used in LiquidityHubs
        bool allowedInSpokes;           // Can be used in Spokes
        bool isActive;                  // Asset operational status
        uint256 registeredAt;           // Registration timestamp
    }

    /// @dev Asset address => AssetProfile
    mapping(address => AssetProfile) public assetProfiles;

    /// @dev Array of all registered asset addresses
    address[] public assetList;

    /// @dev Symbol => asset address (for symbol-based lookups)
    mapping(string => address) public assetsBySymbol;

    /// @notice Emitted when an asset is registered
    event AssetRegistered(address indexed assetAddress, string symbol, string name);

    /// @notice Emitted when asset profile is updated
    event AssetProfileUpdated(address indexed assetAddress);

    /// @notice Emitted when asset oracle is updated
    event AssetOracleUpdated(address indexed assetAddress, address indexed oracleAddress);

    /// @notice Emitted when asset is deactivated
    event AssetDeactivated(address indexed assetAddress);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initialize the AssetRegistry contract
     * @param _admin Administrator address
     */
    function initialize(address _admin) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(OPERATOR_ROLE, _admin);
    }

    /**
     * @notice Register a new asset
     * @param assetAddress ERC20 token address
     * @param symbol Asset symbol
     * @param name Asset name
     * @param decimals Token decimals
     * @param oracleAddress Oracle contract address
     * @param volatilityIndex Volatility score (0-10000)
     * @param allowedInHubs Can be used in Hubs
     * @param allowedInSpokes Can be used in Spokes
     */
    function registerAsset(
        address assetAddress,
        string memory symbol,
        string memory name,
        uint8 decimals,
        address oracleAddress,
        uint256 volatilityIndex,
        bool allowedInHubs,
        bool allowedInSpokes
    ) external onlyRole(OPERATOR_ROLE) {
        require(assetAddress != address(0), "AssetRegistry: zero address");
        require(assetProfiles[assetAddress].assetAddress == address(0), "AssetRegistry: asset already registered");
        require(assetsBySymbol[symbol] == address(0), "AssetRegistry: symbol already taken");
        require(volatilityIndex <= 10000, "AssetRegistry: invalid volatility index");

        assetProfiles[assetAddress] = AssetProfile({
            assetAddress: assetAddress,
            symbol: symbol,
            name: name,
            decimals: decimals,
            oracleAddress: oracleAddress,
            volatilityIndex: volatilityIndex,
            allowedInHubs: allowedInHubs,
            allowedInSpokes: allowedInSpokes,
            isActive: true,
            registeredAt: block.timestamp
        });

        assetList.push(assetAddress);
        assetsBySymbol[symbol] = assetAddress;

        emit AssetRegistered(assetAddress, symbol, name);
    }

    /**
     * @notice Update asset oracle
     * @param assetAddress Asset to update
     * @param oracleAddress New oracle address
     */
    function updateAssetOracle(
        address assetAddress,
        address oracleAddress
    ) external onlyRole(OPERATOR_ROLE) {
        require(assetProfiles[assetAddress].isActive, "AssetRegistry: asset not active");
        require(oracleAddress != address(0), "AssetRegistry: zero address");

        assetProfiles[assetAddress].oracleAddress = oracleAddress;

        emit AssetOracleUpdated(assetAddress, oracleAddress);
    }

    /**
     * @notice Update asset profile
     * @param assetAddress Asset to update
     * @param volatilityIndex New volatility score
     * @param allowedInHubs Can be used in Hubs
     * @param allowedInSpokes Can be used in Spokes
     */
    function updateAssetProfile(
        address assetAddress,
        uint256 volatilityIndex,
        bool allowedInHubs,
        bool allowedInSpokes
    ) external onlyRole(OPERATOR_ROLE) {
        require(assetProfiles[assetAddress].isActive, "AssetRegistry: asset not active");
        require(volatilityIndex <= 10000, "AssetRegistry: invalid volatility index");

        assetProfiles[assetAddress].volatilityIndex = volatilityIndex;
        assetProfiles[assetAddress].allowedInHubs = allowedInHubs;
        assetProfiles[assetAddress].allowedInSpokes = allowedInSpokes;

        emit AssetProfileUpdated(assetAddress);
    }

    /**
     * @notice Deactivate an asset
     * @param assetAddress Asset to deactivate
     */
    function deactivateAsset(address assetAddress) external onlyRole(OPERATOR_ROLE) {
        require(assetProfiles[assetAddress].isActive, "AssetRegistry: asset already inactive");
        assetProfiles[assetAddress].isActive = false;
        emit AssetDeactivated(assetAddress);
    }

    /**
     * @notice Reactivate an asset
     * @param assetAddress Asset to reactivate
     */
    function reactivateAsset(address assetAddress) external onlyRole(OPERATOR_ROLE) {
        require(!assetProfiles[assetAddress].isActive, "AssetRegistry: asset already active");
        assetProfiles[assetAddress].isActive = true;
    }

    /**
     * @notice Get asset by symbol
     * @param symbol Asset symbol
     * @return Asset address
     */
    function getAssetBySymbol(string memory symbol) external view returns (address) {
        return assetsBySymbol[symbol];
    }

    /**
     * @notice Get all registered assets
     * @return Array of asset addresses
     */
    function getAllAssets() external view returns (address[] memory) {
        return assetList;
    }

    /**
     * @notice Get active assets only
     * @return Array of active asset addresses
     */
    function getActiveAssets() external view returns (address[] memory) {
        uint256 activeCount = 0;
        for (uint256 i = 0; i < assetList.length; i++) {
            if (assetProfiles[assetList[i]].isActive) {
                activeCount++;
            }
        }

        address[] memory activeAssets = new address[](activeCount);
        uint256 index = 0;
        for (uint256 i = 0; i < assetList.length; i++) {
            if (assetProfiles[assetList[i]].isActive) {
                activeAssets[index] = assetList[i];
                index++;
            }
        }

        return activeAssets;
    }

    /**
     * @notice Get assets allowed in Hubs
     * @return Array of Hub-compatible asset addresses
     */
    function getHubAssets() external view returns (address[] memory) {
        uint256 hubCount = 0;
        for (uint256 i = 0; i < assetList.length; i++) {
            if (assetProfiles[assetList[i]].isActive && assetProfiles[assetList[i]].allowedInHubs) {
                hubCount++;
            }
        }

        address[] memory hubAssets = new address[](hubCount);
        uint256 index = 0;
        for (uint256 i = 0; i < assetList.length; i++) {
            if (assetProfiles[assetList[i]].isActive && assetProfiles[assetList[i]].allowedInHubs) {
                hubAssets[index] = assetList[i];
                index++;
            }
        }

        return hubAssets;
    }

    /**
     * @notice Get assets allowed in Spokes
     * @return Array of Spoke-compatible asset addresses
     */
    function getSpokeAssets() external view returns (address[] memory) {
        uint256 spokeCount = 0;
        for (uint256 i = 0; i < assetList.length; i++) {
            if (assetProfiles[assetList[i]].isActive && assetProfiles[assetList[i]].allowedInSpokes) {
                spokeCount++;
            }
        }

        address[] memory spokeAssets = new address[](spokeCount);
        uint256 index = 0;
        for (uint256 i = 0; i < assetList.length; i++) {
            if (assetProfiles[assetList[i]].isActive && assetProfiles[assetList[i]].allowedInSpokes) {
                spokeAssets[index] = assetList[i];
                index++;
            }
        }

        return spokeAssets;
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
