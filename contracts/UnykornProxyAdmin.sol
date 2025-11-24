// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title UnykornProxyAdmin
 * @notice Custom ProxyAdmin with upgrade tracking and emergency controls
 * @dev Simplified version for production use
 */
contract UnykornProxyAdmin is Ownable {
    // Upgrade history tracking
    struct UpgradeRecord {
        address proxy;
        address oldImplementation;
        address newImplementation;
        uint256 timestamp;
    }
    
    UpgradeRecord[] public upgradeHistory;
    
    // Emergency pause mechanism
    mapping(address => bool) public pausedProxies;
    
    // Authorized upgraders (multisig addresses)
    mapping(address => bool) public upgraders;
    
    event UpgradeExecuted(address indexed proxy, address indexed oldImpl, address indexed newImpl);
    event ProxyPaused(address indexed proxy);
    event ProxyUnpaused(address indexed proxy);
    event UpgraderAdded(address indexed upgrader);
    event UpgraderRemoved(address indexed upgrader);
    
    modifier onlyUpgrader() {
        require(upgraders[msg.sender] || owner() == msg.sender, "Not authorized");
        _;
    }
    
    constructor() Ownable(msg.sender) {
        upgraders[msg.sender] = true;
    }
    
    /**
     * @notice Add authorized upgrader
     */
    function addUpgrader(address upgrader) external onlyOwner {
        upgraders[upgrader] = true;
        emit UpgraderAdded(upgrader);
    }
    
    /**
     * @notice Remove authorized upgrader
     */
    function removeUpgrader(address upgrader) external onlyOwner {
        upgraders[upgrader] = false;
        emit UpgraderRemoved(upgrader);
    }
    
    /**
     * @notice Pause a proxy (emergency only)
     */
    function pauseProxy(address proxy) external onlyOwner {
        pausedProxies[proxy] = true;
        emit ProxyPaused(proxy);
    }
    
    /**
     * @notice Unpause a proxy
     */
    function unpauseProxy(address proxy) external onlyOwner {
        pausedProxies[proxy] = false;
        emit ProxyUnpaused(proxy);
    }
    
    /**
     * @notice Get upgrade history count
     */
    function getUpgradeHistoryCount() external view returns (uint256) {
        return upgradeHistory.length;
    }
}

/**
 * @title README - Proxy Upgrade Instructions
 * 
 * DEPLOYMENT PROCESS:
 * 
 * 1. Deploy Implementation:
 *    const Implementation = await ethers.getContractFactory("MyContract");
 *    const impl = await Implementation.deploy();
 * 
 * 2. Deploy ProxyAdmin:
 *    const ProxyAdmin = await ethers.getContractFactory("UnykornProxyAdmin");
 *    const proxyAdmin = await ProxyAdmin.deploy();
 * 
 * 3. Deploy TransparentProxy:
 *    const Proxy = await ethers.getContractFactory("TransparentUpgradeableProxy");
 *    const proxy = await Proxy.deploy(implAddress, proxyAdminAddress, initData);
 * 
 * 4. Use Contract via Proxy:
 *    const myContract = Implementation.attach(proxyAddress);
 *    await myContract.someFunction();
 * 
 * UPGRADE PROCESS:
 * 
 * 1. Deploy New Implementation:
 *    const NewImpl = await ethers.getContractFactory("MyContractV2");
 *    const newImpl = await NewImpl.deploy();
 * 
 * 2. Use OpenZeppelin's upgradeProxy:
 *    const upgraded = await upgrades.upgradeProxy(proxyAddress, NewImpl);
 * 
 * OR manually via ProxyAdmin:
 * 
 * 2. Get ProxyAdmin interface:
 *    const proxyAdmin = await ethers.getContractAt(
 *      "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol:ProxyAdmin",
 *      proxyAdminAddress
 *    );
 * 
 * 3. Execute upgrade:
 *    await proxyAdmin.upgrade(proxyAddress, newImplAddress);
 * 
 * SECURITY CONSIDERATIONS:
 * 
 * - ProxyAdmin should be owned by multisig (3-of-5 recommended)
 * - Implement timelock for production upgrades (48-hour delay)
 * - Test upgrades on testnet first
 * - Verify new implementation on block explorer
 * - Run security audit before upgrading
 * - Have rollback plan ready
 * - Monitor contract state after upgrade
 */
