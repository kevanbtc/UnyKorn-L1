// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";

/**
 * @title StorageValidator
 * @notice Validates storage layout compatibility before upgrades
 * @dev Prevents storage collision errors that break proxies
 *      Generates upgrade safety reports
 */
contract StorageValidator is UUPSUpgradeable, AccessControlUpgradeable {
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 public constant VALIDATOR_ROLE = keccak256("VALIDATOR_ROLE");

    /// @notice Storage slot information
    struct StorageSlot {
        uint256 slot;
        bytes32 typeHash;
        string varName;
        bool exists;
    }

    /// @notice Contract storage layout
    struct StorageLayout {
        uint256 slotCount;
        bytes32 layoutHash;
        uint256 lastValidated;
        bool isRegistered;
    }

    /// @notice Storage layouts per contract
    mapping(address => StorageLayout) public contractLayouts;

    /// @notice Registered contracts
    address[] public registeredContracts;

    /// @notice Storage slot details per contract
    mapping(address => mapping(uint256 => StorageSlot)) public storageSlots;

    event LayoutRegistered(address indexed contractAddress, bytes32 layoutHash, uint256 slotCount);
    event UpgradeValidated(address indexed oldImpl, address indexed newImpl, bool safe);
    event CollisionDetected(address indexed contractAddress, uint256 slot, string reason);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(address _admin) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(UPGRADER_ROLE, _admin);
        _grantRole(VALIDATOR_ROLE, _admin);
    }

    /**
     * @notice Register storage layout for contract
     * @param contractAddress Contract address
     * @param slotCount Number of storage slots
     * @param layoutHash Hash of storage layout
     */
    function registerLayout(
        address contractAddress,
        uint256 slotCount,
        bytes32 layoutHash
    ) external onlyRole(VALIDATOR_ROLE) {
        require(contractAddress != address(0), "Invalid contract address");

        StorageLayout storage layout = contractLayouts[contractAddress];

        if (!layout.isRegistered) {
            registeredContracts.push(contractAddress);
        }

        layout.slotCount = slotCount;
        layout.layoutHash = layoutHash;
        layout.lastValidated = block.timestamp;
        layout.isRegistered = true;

        emit LayoutRegistered(contractAddress, layoutHash, slotCount);
    }

    /**
     * @notice Register storage slot details
     * @param contractAddress Contract address
     * @param slot Slot number
     * @param typeHash Type hash
     * @param varName Variable name
     */
    function registerSlot(
        address contractAddress,
        uint256 slot,
        bytes32 typeHash,
        string calldata varName
    ) external onlyRole(VALIDATOR_ROLE) {
        StorageSlot storage slotData = storageSlots[contractAddress][slot];
        
        slotData.slot = slot;
        slotData.typeHash = typeHash;
        slotData.varName = varName;
        slotData.exists = true;
    }

    /**
     * @notice Validate upgrade compatibility
     * @param oldImplementation Current implementation
     * @param newImplementation New implementation
     * @return safe True if upgrade is storage-safe
     */
    function validateUpgrade(address oldImplementation, address newImplementation)
        external
        view
        returns (bool safe)
    {
        StorageLayout memory oldLayout = contractLayouts[oldImplementation];
        StorageLayout memory newLayout = contractLayouts[newImplementation];

        // Both layouts must be registered
        if (!oldLayout.isRegistered || !newLayout.isRegistered) {
            return false;
        }

        // New implementation must have >= slots (can only add, not remove/reorder)
        if (newLayout.slotCount < oldLayout.slotCount) {
            return false;
        }

        // Validate existing slots match
        for (uint256 i = 0; i < oldLayout.slotCount; i++) {
            StorageSlot memory oldSlot = storageSlots[oldImplementation][i];
            StorageSlot memory newSlot = storageSlots[newImplementation][i];

            if (!oldSlot.exists || !newSlot.exists) {
                continue; // Skip unregistered slots
            }

            // Type hashes must match (same type)
            if (oldSlot.typeHash != newSlot.typeHash) {
                return false;
            }
        }

        safe = true;
    }

    /**
     * @notice Detect storage collisions
     * @param contractAddress Contract to check
     * @return hasCollision True if collisions detected
     * @return collisions Array of collision slot numbers
     */
    function detectCollisions(address contractAddress)
        external
        view
        returns (bool hasCollision, uint256[] memory collisions)
    {
        StorageLayout memory layout = contractLayouts[contractAddress];
        
        if (!layout.isRegistered) {
            return (false, new uint256[](0));
        }

        // Check for duplicate slot usage
        uint256[] memory tempCollisions = new uint256[](layout.slotCount);
        uint256 collisionCount = 0;

        for (uint256 i = 0; i < layout.slotCount; i++) {
            StorageSlot memory slot = storageSlots[contractAddress][i];
            
            if (!slot.exists) continue;

            // Check if another slot claims the same position
            for (uint256 j = i + 1; j < layout.slotCount; j++) {
                StorageSlot memory otherSlot = storageSlots[contractAddress][j];
                
                if (otherSlot.exists && otherSlot.slot == slot.slot) {
                    tempCollisions[collisionCount++] = slot.slot;
                    break;
                }
            }
        }

        // Create properly sized array
        collisions = new uint256[](collisionCount);
        for (uint256 i = 0; i < collisionCount; i++) {
            collisions[i] = tempCollisions[i];
        }

        hasCollision = collisionCount > 0;
    }

    /**
     * @notice Generate upgrade safety report
     * @param oldImpl Old implementation
     * @param newImpl New implementation
     * @return safe Safe for upgrade
     * @return addedSlots Number of slots added
     * @return warnings Warning messages
     */
    function generateSafetyReport(address oldImpl, address newImpl)
        external
        view
        returns (
            bool safe,
            uint256 addedSlots,
            string[] memory warnings
        )
    {
        StorageLayout memory oldLayout = contractLayouts[oldImpl];
        StorageLayout memory newLayout = contractLayouts[newImpl];

        string[] memory tempWarnings = new string[](10);
        uint256 warningCount = 0;

        // Check registration
        if (!oldLayout.isRegistered) {
            tempWarnings[warningCount++] = "Old implementation not registered";
            safe = false;
        }

        if (!newLayout.isRegistered) {
            tempWarnings[warningCount++] = "New implementation not registered";
            safe = false;
        }

        if (!oldLayout.isRegistered || !newLayout.isRegistered) {
            warnings = new string[](warningCount);
            for (uint256 i = 0; i < warningCount; i++) {
                warnings[i] = tempWarnings[i];
            }
            return (safe, 0, warnings);
        }

        // Calculate added slots
        if (newLayout.slotCount >= oldLayout.slotCount) {
            addedSlots = newLayout.slotCount - oldLayout.slotCount;
        } else {
            tempWarnings[warningCount++] = "Storage slots removed - UNSAFE";
            safe = false;
        }

        // Check existing slots
        for (uint256 i = 0; i < oldLayout.slotCount; i++) {
            StorageSlot memory oldSlot = storageSlots[oldImpl][i];
            StorageSlot memory newSlot = storageSlots[newImpl][i];

            if (oldSlot.exists && newSlot.exists) {
                if (oldSlot.typeHash != newSlot.typeHash) {
                    tempWarnings[warningCount++] = string(
                        abi.encodePacked("Type mismatch at slot ", _uint2str(i))
                    );
                    safe = false;
                }
            }
        }

        // If no warnings generated, mark as safe
        if (warningCount == 0) {
            safe = true;
        }

        // Create properly sized warnings array
        warnings = new string[](warningCount);
        for (uint256 i = 0; i < warningCount; i++) {
            warnings[i] = tempWarnings[i];
        }
    }

    /**
     * @notice Get contract storage layout
     * @param contractAddress Contract address
     * @return layout Storage layout
     */
    function getLayout(address contractAddress)
        external
        view
        returns (StorageLayout memory layout)
    {
        layout = contractLayouts[contractAddress];
    }

    /**
     * @notice Get storage slot details
     * @param contractAddress Contract address
     * @param slot Slot number
     * @return slotData Storage slot data
     */
    function getSlot(address contractAddress, uint256 slot)
        external
        view
        returns (StorageSlot memory slotData)
    {
        slotData = storageSlots[contractAddress][slot];
    }

    /**
     * @notice Get all registered contracts
     * @return contracts Array of contract addresses
     */
    function getRegisteredContracts() external view returns (address[] memory contracts) {
        contracts = registeredContracts;
    }

    /**
     * @notice Convert uint to string (helper)
     */
    function _uint2str(uint256 _i) internal pure returns (string memory str) {
        if (_i == 0) {
            return "0";
        }
        
        uint256 j = _i;
        uint256 length;
        
        while (j != 0) {
            length++;
            j /= 10;
        }
        
        bytes memory bstr = new bytes(length);
        uint256 k = length;
        j = _i;
        
        while (j != 0) {
            bstr[--k] = bytes1(uint8(48 + j % 10));
            j /= 10;
        }
        
        str = string(bstr);
    }

    /**
     * @dev Authorize upgrade (UUPS pattern)
     */
    function _authorizeUpgrade(address newImplementation)
        internal
        override
        onlyRole(UPGRADER_ROLE)
    {}
}
