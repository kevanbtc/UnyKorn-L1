// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";

/**
 * @title HubRegistry
 * @notice Central registry for managing multiple LiquidityHub instances
 * @dev Allows discovery and management of all Hubs in the Unykorn ecosystem
 * 
 * Architecture:
 * - Single source of truth for all LiquidityHub deployments
 * - Enables multi-hub strategies (e.g., ULH-Stable, ULH-Prime, ULH-Celtic)
 * - Supports dynamic Hub activation/deactivation for governance
 */
contract HubRegistry is UUPSUpgradeable, AccessControlUpgradeable {
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");

    /// @notice Hub metadata
    struct HubInfo {
        address hubAddress;         // LiquidityHub contract address
        string name;                // Hub display name
        string hubType;             // Hub category (e.g., "Stable", "Prime", "RWA")
        bool isActive;              // Hub operational status
        uint256 registeredAt;       // Registration timestamp
    }

    /// @dev Hub address => HubInfo
    mapping(address => HubInfo) public hubs;

    /// @dev Array of all registered Hub addresses
    address[] public hubList;

    /// @dev Hub name => hub address (for name-based lookups)
    mapping(string => address) public hubsByName;

    /// @notice Emitted when a Hub is registered
    event HubRegistered(address indexed hubAddress, string name, string hubType);

    /// @notice Emitted when a Hub is deactivated
    event HubDeactivated(address indexed hubAddress);

    /// @notice Emitted when a Hub is reactivated
    event HubReactivated(address indexed hubAddress);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initialize the HubRegistry contract
     * @param _admin Administrator address (receives DEFAULT_ADMIN_ROLE)
     */
    function initialize(address _admin) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(OPERATOR_ROLE, _admin);
    }

    /**
     * @notice Register a new LiquidityHub
     * @param hubAddress LiquidityHub contract address
     * @param name Hub display name (must be unique)
     * @param hubType Hub category
     */
    function registerHub(
        address hubAddress,
        string memory name,
        string memory hubType
    ) external onlyRole(OPERATOR_ROLE) {
        require(hubAddress != address(0), "HubRegistry: zero address");
        require(hubs[hubAddress].hubAddress == address(0), "HubRegistry: hub already registered");
        require(hubsByName[name] == address(0), "HubRegistry: name already taken");

        hubs[hubAddress] = HubInfo({
            hubAddress: hubAddress,
            name: name,
            hubType: hubType,
            isActive: true,
            registeredAt: block.timestamp
        });

        hubList.push(hubAddress);
        hubsByName[name] = hubAddress;

        emit HubRegistered(hubAddress, name, hubType);
    }

    /**
     * @notice Deactivate a Hub
     * @param hubAddress Hub to deactivate
     */
    function deactivateHub(address hubAddress) external onlyRole(OPERATOR_ROLE) {
        require(hubs[hubAddress].isActive, "HubRegistry: hub already inactive");
        hubs[hubAddress].isActive = false;
        emit HubDeactivated(hubAddress);
    }

    /**
     * @notice Reactivate a Hub
     * @param hubAddress Hub to reactivate
     */
    function reactivateHub(address hubAddress) external onlyRole(OPERATOR_ROLE) {
        require(!hubs[hubAddress].isActive, "HubRegistry: hub already active");
        hubs[hubAddress].isActive = true;
        emit HubReactivated(hubAddress);
    }

    /**
     * @notice Get Hub by name
     * @param name Hub name
     * @return Hub address
     */
    function getHubByName(string memory name) external view returns (address) {
        return hubsByName[name];
    }

    /**
     * @notice Get all registered Hubs
     * @return Array of Hub addresses
     */
    function getAllHubs() external view returns (address[] memory) {
        return hubList;
    }

    /**
     * @notice Get active Hubs only
     * @return Array of active Hub addresses
     */
    function getActiveHubs() external view returns (address[] memory) {
        uint256 activeCount = 0;
        for (uint256 i = 0; i < hubList.length; i++) {
            if (hubs[hubList[i]].isActive) {
                activeCount++;
            }
        }

        address[] memory activeHubs = new address[](activeCount);
        uint256 index = 0;
        for (uint256 i = 0; i < hubList.length; i++) {
            if (hubs[hubList[i]].isActive) {
                activeHubs[index] = hubList[i];
                index++;
            }
        }

        return activeHubs;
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
