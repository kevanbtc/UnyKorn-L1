// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";

/**
 * @title ComplianceRegistry
 * @notice KYC/AML whitelist registry for Unykorn Liquidity Hub System
 * @dev Manages user compliance status for supply and borrow operations
 * 
 * Architecture:
 * - Compliance operators (e.g., KYC providers) update user statuses
 * - Spokes query this registry before allowing deposit/borrow
 * - Supports granular permissions (canSupply vs canBorrow)
 * - Batch operations for efficient multi-user updates
 * 
 * Example Deployments:
 * - CelticSpoke: Only Celtic Bank verified customers can borrow
 * - FTHSpoke: Only FTH/FTHB KYC'd users can supply/borrow
 * - Public Hubs: Anyone can supply, but borrowing requires KYC
 */
contract ComplianceRegistry is UUPSUpgradeable, AccessControlUpgradeable {
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    bytes32 public constant COMPLIANCE_OPERATOR_ROLE = keccak256("COMPLIANCE_OPERATOR_ROLE");

    /// @notice User compliance status
    struct ComplianceStatus {
        bool canSupply;                 // Can deposit collateral
        bool canBorrow;                 // Can borrow assets
        uint256 lastUpdated;            // Last status update timestamp
        string kycProvider;             // KYC provider name (e.g., "Celtic", "FTH", "SumSub")
        string complianceTier;          // Compliance tier (e.g., "Basic", "Verified", "Institutional")
    }

    /// @dev User address => ComplianceStatus
    mapping(address => ComplianceStatus) public userCompliance;

    /// @dev Array of all registered users
    address[] public userList;

    /// @notice Emitted when user compliance status is updated
    event ComplianceStatusUpdated(
        address indexed user,
        bool canSupply,
        bool canBorrow,
        string kycProvider
    );

    /// @notice Emitted when compliance operator is added
    event ComplianceOperatorAdded(address indexed operator);

    /// @notice Emitted when compliance operator is removed
    event ComplianceOperatorRemoved(address indexed operator);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initialize the ComplianceRegistry contract
     * @param _admin Administrator address
     */
    function initialize(address _admin) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(OPERATOR_ROLE, _admin);
    }

    /**
     * @notice Set user compliance status
     * @param user User address
     * @param _canSupply Can deposit collateral
     * @param _canBorrow Can borrow assets
     * @param kycProvider KYC provider name
     * @param complianceTier Compliance tier
     */
    function setUserCompliance(
        address user,
        bool _canSupply,
        bool _canBorrow,
        string memory kycProvider,
        string memory complianceTier
    ) external onlyRole(COMPLIANCE_OPERATOR_ROLE) {
        require(user != address(0), "ComplianceRegistry: zero address");

        // Add to user list if first time
        if (userCompliance[user].lastUpdated == 0) {
            userList.push(user);
        }

        userCompliance[user] = ComplianceStatus({
            canSupply: _canSupply,
            canBorrow: _canBorrow,
            lastUpdated: block.timestamp,
            kycProvider: kycProvider,
            complianceTier: complianceTier
        });

        emit ComplianceStatusUpdated(user, _canSupply, _canBorrow, kycProvider);
    }

    /**
     * @notice Batch set compliance status
     * @param users Array of user addresses
     * @param _canSupply Can deposit collateral (applied to all)
     * @param _canBorrow Can borrow assets (applied to all)
     * @param kycProvider KYC provider name (applied to all)
     * @param complianceTier Compliance tier (applied to all)
     */
    function batchSetCompliance(
        address[] memory users,
        bool _canSupply,
        bool _canBorrow,
        string memory kycProvider,
        string memory complianceTier
    ) external onlyRole(COMPLIANCE_OPERATOR_ROLE) {
        for (uint256 i = 0; i < users.length; i++) {
            address user = users[i];
            require(user != address(0), "ComplianceRegistry: zero address");

            // Add to user list if first time
            if (userCompliance[user].lastUpdated == 0) {
                userList.push(user);
            }

            userCompliance[user] = ComplianceStatus({
                canSupply: _canSupply,
                canBorrow: _canBorrow,
                lastUpdated: block.timestamp,
                kycProvider: kycProvider,
                complianceTier: complianceTier
            });

            emit ComplianceStatusUpdated(user, _canSupply, _canBorrow, kycProvider);
        }
    }

    /**
     * @notice Revoke user compliance (emergency)
     * @param user User address
     */
    function revokeCompliance(address user) external onlyRole(COMPLIANCE_OPERATOR_ROLE) {
        userCompliance[user].canSupply = false;
        userCompliance[user].canBorrow = false;
        userCompliance[user].lastUpdated = block.timestamp;

        emit ComplianceStatusUpdated(user, false, false, userCompliance[user].kycProvider);
    }

    /**
     * @notice Check if user can supply
     * @param user User address
     * @return True if user can supply
     */
    function canSupply(address user) external view returns (bool) {
        return userCompliance[user].canSupply;
    }

    /**
     * @notice Check if user can borrow
     * @param user User address
     * @return True if user can borrow
     */
    function canBorrow(address user) external view returns (bool) {
        return userCompliance[user].canBorrow;
    }

    /**
     * @notice Get user compliance details
     * @param user User address
     * @return ComplianceStatus record
     */
    function getUserCompliance(address user) external view returns (ComplianceStatus memory) {
        return userCompliance[user];
    }

    /**
     * @notice Get all registered users
     * @return Array of user addresses
     */
    function getAllUsers() external view returns (address[] memory) {
        return userList;
    }

    /**
     * @notice Get users by KYC provider
     * @param kycProvider KYC provider name
     * @return Array of user addresses
     */
    function getUsersByKycProvider(string memory kycProvider) external view returns (address[] memory) {
        uint256 count = 0;
        for (uint256 i = 0; i < userList.length; i++) {
            if (
                keccak256(abi.encodePacked(userCompliance[userList[i]].kycProvider)) ==
                keccak256(abi.encodePacked(kycProvider))
            ) {
                count++;
            }
        }

        address[] memory providerUsers = new address[](count);
        uint256 index = 0;
        for (uint256 i = 0; i < userList.length; i++) {
            if (
                keccak256(abi.encodePacked(userCompliance[userList[i]].kycProvider)) ==
                keccak256(abi.encodePacked(kycProvider))
            ) {
                providerUsers[index] = userList[i];
                index++;
            }
        }

        return providerUsers;
    }

    /**
     * @notice Add compliance operator
     * @param operator Address to grant COMPLIANCE_OPERATOR_ROLE
     */
    function addComplianceOperator(address operator) external onlyRole(OPERATOR_ROLE) {
        _grantRole(COMPLIANCE_OPERATOR_ROLE, operator);
        emit ComplianceOperatorAdded(operator);
    }

    /**
     * @notice Remove compliance operator
     * @param operator Address to revoke COMPLIANCE_OPERATOR_ROLE
     */
    function removeComplianceOperator(address operator) external onlyRole(OPERATOR_ROLE) {
        _revokeRole(COMPLIANCE_OPERATOR_ROLE, operator);
        emit ComplianceOperatorRemoved(operator);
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
