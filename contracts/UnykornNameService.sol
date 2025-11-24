// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title UnykornNameService (UNS)
 * @notice Simple name resolution for Unykorn addresses
 * 
 * Maps franchise/TLD names to addresses and vice versa:
 * - "atlanta.nil.ai" → 0x123...
 * - 0x123... → "atlanta.nil.ai"
 * 
 * Integrates with Blockscout to display human-readable names
 * instead of hex addresses throughout the explorer.
 */
contract UnykornNameService is AccessControl {
    
    bytes32 public constant REGISTRAR_ROLE = keccak256("REGISTRAR_ROLE");
    
    // Forward resolution: name → address
    mapping(bytes32 => address) public names;
    
    // Reverse resolution: address → name
    mapping(address => string) public reverseNames;
    
    // Name metadata
    struct NameInfo {
        string name;
        address owner;
        uint256 registeredAt;
        string category; // "franchise", "tld", "validator", "user"
        bool active;
    }
    
    mapping(bytes32 => NameInfo) public nameInfo;
    
    // Events
    event NameRegistered(string name, address indexed owner, string category);
    event NameTransferred(string name, address indexed from, address indexed to);
    event NameRevoked(string name, address indexed owner);
    
    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(REGISTRAR_ROLE, msg.sender);
    }
    
    /**
     * @notice Register a name for an address
     */
    function registerName(
        string memory name,
        address owner,
        string memory category
    ) external onlyRole(REGISTRAR_ROLE) {
        require(owner != address(0), "Invalid owner");
        require(bytes(name).length > 0, "Empty name");
        
        bytes32 node = _namehash(name);
        require(names[node] == address(0), "Name already registered");
        
        names[node] = owner;
        reverseNames[owner] = name;
        
        nameInfo[node] = NameInfo({
            name: name,
            owner: owner,
            registeredAt: block.timestamp,
            category: category,
            active: true
        });
        
        emit NameRegistered(name, owner, category);
    }
    
    /**
     * @notice Batch register names (for initial TLD/franchise seeding)
     */
    function batchRegister(
        string[] memory nameList,
        address[] memory owners,
        string[] memory categories
    ) external onlyRole(REGISTRAR_ROLE) {
        require(
            nameList.length == owners.length && owners.length == categories.length,
            "Length mismatch"
        );
        
        for (uint256 i = 0; i < nameList.length; i++) {
            if (bytes(nameList[i]).length > 0 && owners[i] != address(0)) {
                bytes32 node = _namehash(nameList[i]);
                
                if (names[node] == address(0)) {
                    names[node] = owners[i];
                    reverseNames[owners[i]] = nameList[i];
                    
                    nameInfo[node] = NameInfo({
                        name: nameList[i],
                        owner: owners[i],
                        registeredAt: block.timestamp,
                        category: categories[i],
                        active: true
                    });
                    
                    emit NameRegistered(nameList[i], owners[i], categories[i]);
                }
            }
        }
    }
    
    /**
     * @notice Transfer name to new owner
     */
    function transferName(string memory name, address newOwner) external {
        bytes32 node = _namehash(name);
        require(names[node] == msg.sender, "Not name owner");
        require(newOwner != address(0), "Invalid new owner");
        
        address oldOwner = msg.sender;
        
        names[node] = newOwner;
        delete reverseNames[oldOwner];
        reverseNames[newOwner] = name;
        
        nameInfo[node].owner = newOwner;
        
        emit NameTransferred(name, oldOwner, newOwner);
    }
    
    /**
     * @notice Revoke a name (admin only)
     */
    function revokeName(string memory name) external onlyRole(DEFAULT_ADMIN_ROLE) {
        bytes32 node = _namehash(name);
        address owner = names[node];
        
        require(owner != address(0), "Name not registered");
        
        delete names[node];
        delete reverseNames[owner];
        nameInfo[node].active = false;
        
        emit NameRevoked(name, owner);
    }
    
    /**
     * @notice Resolve name to address
     */
    function resolve(string memory name) external view returns (address) {
        return names[_namehash(name)];
    }
    
    /**
     * @notice Reverse lookup: address to name
     */
    function reverseLookup(address addr) external view returns (string memory) {
        return reverseNames[addr];
    }
    
    /**
     * @notice Get full name information
     */
    function getNameInfo(string memory name) external view returns (NameInfo memory) {
        return nameInfo[_namehash(name)];
    }
    
    /**
     * @notice Check if name is available
     */
    function isAvailable(string memory name) external view returns (bool) {
        return names[_namehash(name)] == address(0);
    }
    
    /**
     * Internal namehash function (simplified)
     */
    function _namehash(string memory name) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked(name));
    }
}
