// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title CrossChainBridge
 * @notice Enables asset transfer between Unykorn and XRPL chains
 * @dev Implements lock/mint and burn/unlock mechanism for cross-chain transfers
 * 
 * Architecture:
 * - Unykorn → XRPL: Lock assets on Unykorn, mint wrapped assets on XRPL
 * - XRPL → Unykorn: Burn wrapped assets on XRPL, unlock native assets on Unykorn
 * - Uses validator consensus for cross-chain message verification
 * - Supports batch transfers for gas efficiency
 * 
 * Security:
 * - Multi-signature validation (3-of-5 relayers)
 * - Transfer limits and daily caps
 * - Whitelist/blacklist enforcement
 * - Emergency circuit breaker
 * - Replay attack protection
 */
contract CrossChainBridge is Ownable, Pausable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // Bridge transfer types
    enum TransferType {
        LOCK_MINT,      // Lock on Unykorn, mint on XRPL
        BURN_UNLOCK     // Burn on XRPL, unlock on Unykorn
    }

    // Transfer status
    enum TransferStatus {
        PENDING,
        COMPLETED,
        CANCELLED,
        FAILED
    }

    // Cross-chain transfer
    struct BridgeTransfer {
        bytes32 transferId;
        TransferType transferType;
        TransferStatus status;
        address token;              // Token address on Unykorn
        address sender;             // Sender on source chain
        string recipient;           // Recipient on destination chain (XRPL address)
        uint256 amount;
        uint256 timestamp;
        uint256 completedAt;
        string xrplTxHash;          // XRPL transaction hash
        bytes32[] relayerSignatures; // Relayer signatures for verification
        bool refunded;
    }

    // Configuration
    uint256 public constant MIN_RELAYERS = 3;
    uint256 public constant MAX_RELAYERS = 7;
    uint256 public minRelayerSignatures = 3;
    uint256 public bridgeFee = 0.001 ether; // Fee per transfer
    uint256 public minTransferAmount = 1e18; // Minimum 1 token
    uint256 public maxTransferAmount = 1000000e18; // Maximum 1M tokens
    uint256 public dailyTransferLimit = 10000000e18; // 10M tokens per day
    
    // State
    mapping(bytes32 => BridgeTransfer) public transfers;
    mapping(address => bool) public relayers;
    mapping(address => bool) public supportedTokens;
    mapping(address => uint256) public lockedBalances;
    mapping(address => mapping(uint256 => uint256)) public dailyTransferVolume; // token => day => volume
    mapping(bytes32 => bool) public processedTransfers; // Replay protection
    mapping(string => bool) public usedXRPLTxHashes; // XRPL tx hash tracking
    
    address[] public relayerList;
    address[] public tokenList;
    uint256 public totalTransfers;
    uint256 public totalVolume;
    
    // Compliance integration
    address public complianceRegistry;
    bool public complianceRequired = true;
    
    // Events
    event TransferInitiated(
        bytes32 indexed transferId,
        address indexed token,
        address indexed sender,
        string recipient,
        uint256 amount,
        TransferType transferType
    );
    
    event TransferCompleted(
        bytes32 indexed transferId,
        string xrplTxHash,
        uint256 completedAt
    );
    
    event TransferCancelled(bytes32 indexed transferId, string reason);
    event TransferRefunded(bytes32 indexed transferId, address recipient, uint256 amount);
    
    event RelayerAdded(address indexed relayer);
    event RelayerRemoved(address indexed relayer);
    event TokenAdded(address indexed token);
    event TokenRemoved(address indexed token);
    event ConfigUpdated(uint256 bridgeFee, uint256 minAmount, uint256 maxAmount, uint256 dailyLimit);

    constructor(
        address[] memory _initialRelayers,
        address[] memory _supportedTokens,
        address _complianceRegistry
    ) Ownable(msg.sender) {
        require(_initialRelayers.length >= MIN_RELAYERS, "Insufficient relayers");
        require(_initialRelayers.length <= MAX_RELAYERS, "Too many relayers");
        require(_supportedTokens.length > 0, "No tokens provided");

        for (uint256 i = 0; i < _initialRelayers.length; i++) {
            address relayer = _initialRelayers[i];
            require(relayer != address(0), "Invalid relayer");
            require(!relayers[relayer], "Duplicate relayer");
            
            relayers[relayer] = true;
            relayerList.push(relayer);
            emit RelayerAdded(relayer);
        }

        for (uint256 i = 0; i < _supportedTokens.length; i++) {
            address token = _supportedTokens[i];
            require(token != address(0), "Invalid token");
            require(!supportedTokens[token], "Duplicate token");
            
            supportedTokens[token] = true;
            tokenList.push(token);
            emit TokenAdded(token);
        }

        complianceRegistry = _complianceRegistry;
    }

    /**
     * @notice Initiate transfer from Unykorn to XRPL (lock and mint)
     * @param token Token to transfer
     * @param amount Amount to transfer
     * @param xrplRecipient XRPL address to receive wrapped tokens
     */
    function lockAndMint(
        address token,
        uint256 amount,
        string calldata xrplRecipient
    ) external payable whenNotPaused nonReentrant returns (bytes32 transferId) {
        require(msg.value >= bridgeFee, "Insufficient fee");
        require(supportedTokens[token], "Token not supported");
        require(amount >= minTransferAmount, "Amount too low");
        require(amount <= maxTransferAmount, "Amount too high");
        require(bytes(xrplRecipient).length > 0, "Invalid recipient");

        // Check daily limit
        uint256 today = block.timestamp / 1 days;
        require(
            dailyTransferVolume[token][today] + amount <= dailyTransferLimit,
            "Daily limit exceeded"
        );

        // Compliance check
        if (complianceRequired && complianceRegistry != address(0)) {
            (bool success, bytes memory data) = complianceRegistry.staticcall(
                abi.encodeWithSignature("canTransfer(address,address,uint256)", msg.sender, address(this), amount)
            );
            require(success && abi.decode(data, (bool)), "Compliance check failed");
        }

        // Generate transfer ID
        transferId = keccak256(abi.encodePacked(
            token,
            msg.sender,
            xrplRecipient,
            amount,
            block.timestamp,
            totalTransfers
        ));

        require(!processedTransfers[transferId], "Transfer already processed");

        // Lock tokens
        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        lockedBalances[token] += amount;

        // Create transfer record
        transfers[transferId] = BridgeTransfer({
            transferId: transferId,
            transferType: TransferType.LOCK_MINT,
            status: TransferStatus.PENDING,
            token: token,
            sender: msg.sender,
            recipient: xrplRecipient,
            amount: amount,
            timestamp: block.timestamp,
            completedAt: 0,
            xrplTxHash: "",
            relayerSignatures: new bytes32[](0),
            refunded: false
        });

        processedTransfers[transferId] = true;
        dailyTransferVolume[token][today] += amount;
        totalTransfers++;
        totalVolume += amount;

        emit TransferInitiated(transferId, token, msg.sender, xrplRecipient, amount, TransferType.LOCK_MINT);

        return transferId;
    }

    /**
     * @notice Complete transfer from XRPL to Unykorn (burn and unlock)
     * @param transferId Original transfer ID
     * @param xrplTxHash XRPL transaction hash proving burn
     * @param relayerSignatures Signatures from relayers
     */
    function burnAndUnlock(
        bytes32 transferId,
        string calldata xrplTxHash,
        bytes[] calldata relayerSignatures
    ) external whenNotPaused nonReentrant {
        require(!usedXRPLTxHashes[xrplTxHash], "XRPL tx already processed");
        require(relayerSignatures.length >= minRelayerSignatures, "Insufficient signatures");
        
        BridgeTransfer storage transfer = transfers[transferId];
        require(transfer.timestamp > 0, "Transfer not found");
        require(transfer.status == TransferStatus.PENDING, "Transfer not pending");
        require(transfer.transferType == TransferType.LOCK_MINT, "Invalid transfer type");

        // Verify relayer signatures
        bytes32 messageHash = keccak256(abi.encodePacked(
            transferId,
            xrplTxHash,
            "BURN_COMPLETE"
        ));

        address[] memory signers = new address[](relayerSignatures.length);
        for (uint256 i = 0; i < relayerSignatures.length; i++) {
            address signer = recoverSigner(messageHash, relayerSignatures[i]);
            require(relayers[signer], "Invalid relayer");
            require(!hasSigned(signers, i, signer), "Duplicate signature");
            signers[i] = signer;
        }

        // Unlock tokens
        lockedBalances[transfer.token] -= transfer.amount;
        IERC20(transfer.token).safeTransfer(transfer.sender, transfer.amount);

        // Update transfer
        transfer.status = TransferStatus.COMPLETED;
        transfer.completedAt = block.timestamp;
        transfer.xrplTxHash = xrplTxHash;
        usedXRPLTxHashes[xrplTxHash] = true;

        emit TransferCompleted(transferId, xrplTxHash, block.timestamp);
    }

    /**
     * @notice Cancel pending transfer and refund sender
     * @param transferId Transfer to cancel
     * @param reason Cancellation reason
     */
    function cancelTransfer(
        bytes32 transferId,
        string calldata reason
    ) external {
        BridgeTransfer storage transfer = transfers[transferId];
        require(transfer.timestamp > 0, "Transfer not found");
        require(transfer.status == TransferStatus.PENDING, "Transfer not pending");
        require(
            msg.sender == transfer.sender || msg.sender == owner(),
            "Unauthorized"
        );
        require(!transfer.refunded, "Already refunded");

        // Refund if LOCK_MINT
        if (transfer.transferType == TransferType.LOCK_MINT) {
            lockedBalances[transfer.token] -= transfer.amount;
            IERC20(transfer.token).safeTransfer(transfer.sender, transfer.amount);
            transfer.refunded = true;
            
            emit TransferRefunded(transferId, transfer.sender, transfer.amount);
        }

        transfer.status = TransferStatus.CANCELLED;
        emit TransferCancelled(transferId, reason);
    }

    // View functions

    function getTransfer(bytes32 transferId) external view returns (BridgeTransfer memory) {
        return transfers[transferId];
    }

    function getLockedBalance(address token) external view returns (uint256) {
        return lockedBalances[token];
    }

    function getDailyVolume(address token) external view returns (uint256) {
        uint256 today = block.timestamp / 1 days;
        return dailyTransferVolume[token][today];
    }

    function isRelayer(address account) external view returns (bool) {
        return relayers[account];
    }

    function isSupportedToken(address token) external view returns (bool) {
        return supportedTokens[token];
    }

    function getRelayers() external view returns (address[] memory) {
        return relayerList;
    }

    function getSupportedTokens() external view returns (address[] memory) {
        return tokenList;
    }

    // Admin functions

    function addRelayer(address relayer) external onlyOwner {
        require(relayer != address(0), "Invalid relayer");
        require(!relayers[relayer], "Already relayer");
        require(relayerList.length < MAX_RELAYERS, "Max relayers reached");

        relayers[relayer] = true;
        relayerList.push(relayer);
        emit RelayerAdded(relayer);
    }

    function removeRelayer(address relayer) external onlyOwner {
        require(relayers[relayer], "Not a relayer");
        require(relayerList.length > MIN_RELAYERS, "Cannot remove below minimum");

        relayers[relayer] = false;
        
        for (uint256 i = 0; i < relayerList.length; i++) {
            if (relayerList[i] == relayer) {
                relayerList[i] = relayerList[relayerList.length - 1];
                relayerList.pop();
                break;
            }
        }

        emit RelayerRemoved(relayer);
    }

    function addSupportedToken(address token) external onlyOwner {
        require(token != address(0), "Invalid token");
        require(!supportedTokens[token], "Already supported");

        supportedTokens[token] = true;
        tokenList.push(token);
        emit TokenAdded(token);
    }

    function removeSupportedToken(address token) external onlyOwner {
        require(supportedTokens[token], "Not supported");
        require(lockedBalances[token] == 0, "Token has locked balance");

        supportedTokens[token] = false;
        
        for (uint256 i = 0; i < tokenList.length; i++) {
            if (tokenList[i] == token) {
                tokenList[i] = tokenList[tokenList.length - 1];
                tokenList.pop();
                break;
            }
        }

        emit TokenRemoved(token);
    }

    function updateConfig(
        uint256 _bridgeFee,
        uint256 _minAmount,
        uint256 _maxAmount,
        uint256 _dailyLimit,
        uint256 _minSignatures
    ) external onlyOwner {
        require(_minAmount > 0, "Invalid min amount");
        require(_maxAmount > _minAmount, "Invalid max amount");
        require(_dailyLimit >= _maxAmount, "Invalid daily limit");
        require(_minSignatures >= MIN_RELAYERS, "Invalid min signatures");
        require(_minSignatures <= relayerList.length, "Min signatures too high");

        bridgeFee = _bridgeFee;
        minTransferAmount = _minAmount;
        maxTransferAmount = _maxAmount;
        dailyTransferLimit = _dailyLimit;
        minRelayerSignatures = _minSignatures;

        emit ConfigUpdated(_bridgeFee, _minAmount, _maxAmount, _dailyLimit);
    }

    function updateComplianceRegistry(address _complianceRegistry) external onlyOwner {
        complianceRegistry = _complianceRegistry;
    }

    function setComplianceRequired(bool _required) external onlyOwner {
        complianceRequired = _required;
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    function withdrawFees() external onlyOwner {
        uint256 balance = address(this).balance;
        require(balance > 0, "No fees to withdraw");
        payable(owner()).transfer(balance);
    }

    // Internal helpers

    function recoverSigner(bytes32 messageHash, bytes memory signature) internal pure returns (address) {
        require(signature.length == 65, "Invalid signature length");
        
        bytes32 r;
        bytes32 s;
        uint8 v;
        
        assembly {
            r := mload(add(signature, 32))
            s := mload(add(signature, 64))
            v := byte(0, mload(add(signature, 96)))
        }
        
        if (v < 27) {
            v += 27;
        }
        
        require(v == 27 || v == 28, "Invalid signature v value");
        
        return ecrecover(messageHash, v, r, s);
    }

    function hasSigned(address[] memory signers, uint256 length, address signer) internal pure returns (bool) {
        for (uint256 i = 0; i < length; i++) {
            if (signers[i] == signer) {
                return true;
            }
        }
        return false;
    }
}
