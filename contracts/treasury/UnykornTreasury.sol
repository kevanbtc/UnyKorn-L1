// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721Receiver.sol";

/**
 * @title UnykornTreasury
 * @notice Sovereign treasury with ERC-6551 token-bound account support
 * @dev Holds ETH backing, manages collateral, tracks on-chain value
 */
contract UnykornTreasury is AccessControl, ReentrancyGuard, IERC721Receiver {
    bytes32 public constant TREASURY_ADMIN_ROLE = keccak256("TREASURY_ADMIN_ROLE");
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    bytes32 public constant AUDITOR_ROLE = keccak256("AUDITOR_ROLE");

    // Treasury vault structure
    struct TreasuryVault {
        uint256 ethBalance;          // ETH held in vault
        uint256 lockedUntil;         // Timelock timestamp
        address vaultNFT;            // ERC-6551 NFT if token-bound
        uint256 vaultNFTId;          // NFT token ID
        string purpose;              // Vault purpose (e.g., "RWA Collateral")
        bool isActive;               // Vault status
    }

    // State variables
    mapping(uint256 => TreasuryVault) public vaults;
    uint256 public vaultCount;
    uint256 public totalLocked;
    uint256 public totalReserves;
    
    // Events
    event VaultCreated(uint256 indexed vaultId, string purpose, uint256 initialBalance);
    event ETHDeposited(uint256 indexed vaultId, uint256 amount, address depositor);
    event ETHWithdrawn(uint256 indexed vaultId, uint256 amount, address recipient);
    event VaultLocked(uint256 indexed vaultId, uint256 lockedUntil);
    event NFTBound(uint256 indexed vaultId, address nftContract, uint256 nftTokenId);
    event ReservesUpdated(uint256 totalReserves, uint256 totalLocked);

    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(TREASURY_ADMIN_ROLE, admin);
        _grantRole(OPERATOR_ROLE, admin);
        _grantRole(AUDITOR_ROLE, admin);
    }

    /**
     * @notice Create new treasury vault
     * @param purpose Vault purpose description
     * @param lockDuration Lock duration in seconds (0 = no lock)
     */
    function createVault(
        string memory purpose,
        uint256 lockDuration
    ) external payable onlyRole(TREASURY_ADMIN_ROLE) returns (uint256) {
        uint256 vaultId = vaultCount++;
        uint256 lockUntil = lockDuration > 0 ? block.timestamp + lockDuration : 0;

        vaults[vaultId] = TreasuryVault({
            ethBalance: msg.value,
            lockedUntil: lockUntil,
            vaultNFT: address(0),
            vaultNFTId: 0,
            purpose: purpose,
            isActive: true
        });

        if (msg.value > 0) {
            totalReserves += msg.value;
            if (lockUntil > 0) {
                totalLocked += msg.value;
            }
        }

        emit VaultCreated(vaultId, purpose, msg.value);
        if (lockUntil > 0) {
            emit VaultLocked(vaultId, lockUntil);
        }

        return vaultId;
    }

    /**
     * @notice Deposit ETH to existing vault
     * @param vaultId Vault identifier
     */
    function depositToVault(uint256 vaultId) 
        external 
        payable 
        onlyRole(OPERATOR_ROLE) 
    {
        require(vaults[vaultId].isActive, "Vault not active");
        require(msg.value > 0, "Must deposit ETH");

        vaults[vaultId].ethBalance += msg.value;
        totalReserves += msg.value;

        if (vaults[vaultId].lockedUntil > block.timestamp) {
            totalLocked += msg.value;
        }

        emit ETHDeposited(vaultId, msg.value, msg.sender);
        emit ReservesUpdated(totalReserves, totalLocked);
    }

    /**
     * @notice Withdraw ETH from vault
     * @param vaultId Vault identifier
     * @param amount Amount to withdraw
     * @param recipient Recipient address
     */
    function withdrawFromVault(
        uint256 vaultId,
        uint256 amount,
        address payable recipient
    ) external nonReentrant onlyRole(TREASURY_ADMIN_ROLE) {
        TreasuryVault storage vault = vaults[vaultId];
        require(vault.isActive, "Vault not active");
        require(vault.ethBalance >= amount, "Insufficient vault balance");
        require(block.timestamp >= vault.lockedUntil, "Vault is locked");

        vault.ethBalance -= amount;
        totalReserves -= amount;

        if (vault.lockedUntil > block.timestamp && totalLocked >= amount) {
            totalLocked -= amount;
        }

        (bool success, ) = recipient.call{value: amount}("");
        require(success, "ETH transfer failed");

        emit ETHWithdrawn(vaultId, amount, recipient);
        emit ReservesUpdated(totalReserves, totalLocked);
    }

    /**
     * @notice Bind vault to ERC-6551 token-bound account
     * @param vaultId Vault identifier
     * @param nftContract NFT contract address
     * @param nftTokenId NFT token ID
     */
    function bindVaultToNFT(
        uint256 vaultId,
        address nftContract,
        uint256 nftTokenId
    ) external onlyRole(TREASURY_ADMIN_ROLE) {
        require(vaults[vaultId].isActive, "Vault not active");
        require(vaults[vaultId].vaultNFT == address(0), "Vault already bound");

        vaults[vaultId].vaultNFT = nftContract;
        vaults[vaultId].vaultNFTId = nftTokenId;

        emit NFTBound(vaultId, nftContract, nftTokenId);
    }

    /**
     * @notice Get vault details
     * @param vaultId Vault identifier
     */
    function getVault(uint256 vaultId) external view returns (
        uint256 ethBalance,
        uint256 lockedUntil,
        address vaultNFT,
        uint256 vaultNFTId,
        string memory purpose,
        bool isActive,
        bool isLocked
    ) {
        TreasuryVault memory vault = vaults[vaultId];
        return (
            vault.ethBalance,
            vault.lockedUntil,
            vault.vaultNFT,
            vault.vaultNFTId,
            vault.purpose,
            vault.isActive,
            vault.lockedUntil > block.timestamp
        );
    }

    /**
     * @notice Get total treasury value
     */
    function getTreasuryValue() external view returns (
        uint256 total,
        uint256 locked,
        uint256 available
    ) {
        return (
            totalReserves,
            totalLocked,
            totalReserves - totalLocked
        );
    }

    /**
     * @notice Receive ETH directly (creates default vault)
     */
    receive() external payable {
        totalReserves += msg.value;
        emit ReservesUpdated(totalReserves, totalLocked);
    }

    /**
     * @notice ERC-721 receiver implementation
     */
    function onERC721Received(
        address,
        address,
        uint256,
        bytes calldata
    ) external pure override returns (bytes4) {
        return this.onERC721Received.selector;
    }
}
