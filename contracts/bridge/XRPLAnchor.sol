// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

/**
 * @title XRPLAnchor
 * @notice Anchors Unykorn chain state to XRPL ledger for cross-chain proof-of-existence
 * @dev Implements merkle tree based state anchoring with cryptographic verification
 * 
 * Architecture:
 * - Unykorn validators submit state roots to this contract
 * - Contract anchors state to XRPL via oracle/relayer network
 * - External parties can verify Unykorn state against XRPL ledger
 * - Supports batch anchoring for gas efficiency
 * 
 * Security:
 * - Multi-signature validation (3-of-5 validators)
 * - Rate limiting on anchor submissions
 * - Emergency pause mechanism
 * - Replay attack protection
 */
contract XRPLAnchor is Ownable, Pausable, ReentrancyGuard {
    using ECDSA for bytes32;

    // State root anchored to XRPL
    struct AnchoredState {
        bytes32 stateRoot;           // Merkle root of Unykorn state
        uint256 blockNumber;         // Unykorn block number
        uint256 timestamp;           // Anchor timestamp
        string xrplTxHash;           // XRPL transaction hash
        bytes32 xrplLedgerHash;      // XRPL ledger hash
        uint256 xrplLedgerIndex;     // XRPL ledger index
        address[] validators;        // Validators who signed this anchor
        bool finalized;              // Whether anchor is finalized on XRPL
    }

    // Validator signature for state root
    struct ValidatorSignature {
        address validator;
        bytes signature;
        uint256 timestamp;
    }

    // Configuration
    uint256 public constant MIN_VALIDATORS = 3;
    uint256 public constant MAX_VALIDATORS = 7;
    uint256 public anchorInterval; // Anchor every 100 blocks
    uint256 public minSignatures;  // Minimum signatures required
    uint256 public anchorFee;      // Fee per anchor operation

    // State
    mapping(uint256 => AnchoredState) public anchors;           // blockNumber => AnchoredState
    mapping(address => bool) public validators;                 // Authorized validators
    mapping(bytes32 => bool) public processedAnchors;          // Replay protection
    mapping(address => uint256) public validatorLastAnchor;    // Rate limiting
    
    address[] public validatorList;
    uint256 public latestAnchoredBlock;
    uint256 public totalAnchors;
    
    // XRPL integration
    address public xrplOracle;      // Oracle for XRPL state verification
    address public relayerNetwork;  // Relayer network address
    
    // Events
    event StateAnchored(
        uint256 indexed blockNumber,
        bytes32 stateRoot,
        string xrplTxHash,
        address[] validators
    );
    
    event AnchorFinalized(
        uint256 indexed blockNumber,
        bytes32 xrplLedgerHash,
        uint256 xrplLedgerIndex
    );
    
    event ValidatorAdded(address indexed validator);
    event ValidatorRemoved(address indexed validator);
    event OracleUpdated(address indexed oldOracle, address indexed newOracle);
    event ConfigUpdated(uint256 anchorInterval, uint256 minSignatures, uint256 anchorFee);

    constructor(
        address[] memory _initialValidators,
        address _xrplOracle,
        address _relayerNetwork
    ) Ownable(msg.sender) {
        // Initialize configuration
        anchorInterval = 100;
        minSignatures = 3;
        anchorFee = 0.01 ether;

        require(_initialValidators.length >= MIN_VALIDATORS, "Insufficient validators");
        require(_initialValidators.length <= MAX_VALIDATORS, "Too many validators");
        require(_xrplOracle != address(0), "Invalid oracle");
        require(_relayerNetwork != address(0), "Invalid relayer");

        for (uint256 i = 0; i < _initialValidators.length; i++) {
            address validator = _initialValidators[i];
            require(validator != address(0), "Invalid validator");
            require(!validators[validator], "Duplicate validator");
            
            validators[validator] = true;
            validatorList.push(validator);
            emit ValidatorAdded(validator);
        }

        xrplOracle = _xrplOracle;
        relayerNetwork = _relayerNetwork;
    }

    /**
     * @notice Submit state root for anchoring to XRPL
     * @param blockNumber Unykorn block number
     * @param stateRoot Merkle root of block state
     * @param signatures Array of validator signatures
     */
    function anchorState(
        uint256 blockNumber,
        bytes32 stateRoot,
        ValidatorSignature[] calldata signatures
    ) external payable whenNotPaused nonReentrant {
        require(msg.value >= anchorFee, "Insufficient fee");
        require(blockNumber > latestAnchoredBlock, "Block already anchored");
        require(blockNumber % anchorInterval == 0, "Invalid anchor interval");
        require(signatures.length >= minSignatures, "Insufficient signatures");
        require(!processedAnchors[stateRoot], "Already processed");

        // Verify signatures
        address[] memory signingValidators = new address[](signatures.length);
        bytes32 messageHash = keccak256(abi.encodePacked(
            blockNumber,
            stateRoot,
            block.chainid,
            address(this)
        ));

        for (uint256 i = 0; i < signatures.length; i++) {
            address signer = recoverSigner(messageHash, signatures[i].signature);
            require(validators[signer], "Invalid validator");
            require(signingValidators[i] != signer, "Duplicate signature");
            
            // Rate limiting
            require(
                block.timestamp >= validatorLastAnchor[signer] + 60,
                "Validator rate limited"
            );
            
            signingValidators[i] = signer;
            validatorLastAnchor[signer] = block.timestamp;
        }

        // Store anchor (XRPL tx hash will be updated by relayer)
        anchors[blockNumber] = AnchoredState({
            stateRoot: stateRoot,
            blockNumber: blockNumber,
            timestamp: block.timestamp,
            xrplTxHash: "",
            xrplLedgerHash: bytes32(0),
            xrplLedgerIndex: 0,
            validators: signingValidators,
            finalized: false
        });

        processedAnchors[stateRoot] = true;
        latestAnchoredBlock = blockNumber;
        totalAnchors++;

        emit StateAnchored(blockNumber, stateRoot, "", signingValidators);
    }

    /**
     * @notice Finalize anchor with XRPL confirmation (called by oracle)
     * @param blockNumber Unykorn block number
     * @param xrplTxHash XRPL transaction hash
     * @param xrplLedgerHash XRPL ledger hash
     * @param xrplLedgerIndex XRPL ledger index
     */
    function finalizeAnchor(
        uint256 blockNumber,
        string calldata xrplTxHash,
        bytes32 xrplLedgerHash,
        uint256 xrplLedgerIndex
    ) external {
        require(msg.sender == xrplOracle || msg.sender == relayerNetwork, "Unauthorized");
        require(anchors[blockNumber].timestamp > 0, "Anchor not found");
        require(!anchors[blockNumber].finalized, "Already finalized");

        anchors[blockNumber].xrplTxHash = xrplTxHash;
        anchors[blockNumber].xrplLedgerHash = xrplLedgerHash;
        anchors[blockNumber].xrplLedgerIndex = xrplLedgerIndex;
        anchors[blockNumber].finalized = true;

        emit AnchorFinalized(blockNumber, xrplLedgerHash, xrplLedgerIndex);
    }

    /**
     * @notice Verify a state proof against anchored root
     * @param blockNumber Block number to verify against
     * @param proof Merkle proof
     * @param leaf Leaf data to verify
     * @return bool Whether proof is valid
     */
    function verifyStateProof(
        uint256 blockNumber,
        bytes32[] calldata proof,
        bytes32 leaf
    ) external view returns (bool) {
        require(anchors[blockNumber].finalized, "Anchor not finalized");
        return MerkleProof.verify(proof, anchors[blockNumber].stateRoot, leaf);
    }

    /**
     * @notice Get anchor details for a block
     * @param blockNumber Block number
     * @return AnchoredState struct
     */
    function getAnchor(uint256 blockNumber) external view returns (AnchoredState memory) {
        return anchors[blockNumber];
    }

    /**
     * @notice Check if a block is anchored and finalized
     * @param blockNumber Block number
     * @return bool Whether block is anchored and finalized
     */
    function isAnchored(uint256 blockNumber) external view returns (bool) {
        return anchors[blockNumber].finalized;
    }

    /**
     * @notice Get latest anchored block number
     * @return uint256 Latest anchored block
     */
    function getLatestAnchor() external view returns (uint256) {
        return latestAnchoredBlock;
    }

    // Admin functions

    function addValidator(address validator) external onlyOwner {
        require(validator != address(0), "Invalid validator");
        require(!validators[validator], "Already validator");
        require(validatorList.length < MAX_VALIDATORS, "Max validators reached");

        validators[validator] = true;
        validatorList.push(validator);
        emit ValidatorAdded(validator);
    }

    function removeValidator(address validator) external onlyOwner {
        require(validators[validator], "Not a validator");
        require(validatorList.length > MIN_VALIDATORS, "Cannot remove below minimum");

        validators[validator] = false;
        
        // Remove from list
        for (uint256 i = 0; i < validatorList.length; i++) {
            if (validatorList[i] == validator) {
                validatorList[i] = validatorList[validatorList.length - 1];
                validatorList.pop();
                break;
            }
        }

        emit ValidatorRemoved(validator);
    }

    function updateOracle(address newOracle) external onlyOwner {
        require(newOracle != address(0), "Invalid oracle");
        address oldOracle = xrplOracle;
        xrplOracle = newOracle;
        emit OracleUpdated(oldOracle, newOracle);
    }

    function updateRelayerNetwork(address newRelayer) external onlyOwner {
        require(newRelayer != address(0), "Invalid relayer");
        relayerNetwork = newRelayer;
    }

    function updateConfig(
        uint256 _anchorInterval,
        uint256 _minSignatures,
        uint256 _anchorFee
    ) external onlyOwner {
        require(_anchorInterval > 0, "Invalid interval");
        require(_minSignatures >= MIN_VALIDATORS, "Invalid min signatures");
        require(_minSignatures <= validatorList.length, "Min signatures too high");

        anchorInterval = _anchorInterval;
        minSignatures = _minSignatures;
        anchorFee = _anchorFee;

        emit ConfigUpdated(_anchorInterval, _minSignatures, _anchorFee);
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

    // View functions

    function getValidators() external view returns (address[] memory) {
        return validatorList;
    }

    function isValidator(address account) external view returns (bool) {
        return validators[account];
    }

    function getAnchorCount() external view returns (uint256) {
        return totalAnchors;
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
}
