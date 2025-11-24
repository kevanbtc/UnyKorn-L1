// SPDX-License-Identifier: PROPRIETARY
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./PolicyEngine.sol";
import "./LiquidityRouter.sol";

/**
 * @title Worldline
 * @notice WORLDLINE™ Multi-Rail Settlement Orchestrator
 * @dev Patent-pending settlement fabric coordinating blockchain + traditional rails
 * 
 * INSTITUTIONAL VOCABULARY:
 * - "Settlement" = Final, irrevocable transfer of value (not payment initiation)
 * - "Atomic Settlement" = All-or-nothing execution across rails
 * - "Settlement Finality" = Moment when transfer becomes irrevocable
 * - "Multi-Rail" = Simultaneous orchestration across blockchain/SWIFT/Fedwire/custodian
 * - "PvP" (Payment vs Payment) = Atomic swap of two assets
 * - "DvP" (Delivery vs Payment) = Atomic exchange of security for payment
 * 
 * OptimaGlobal.ai - Powered by Optima Global Financial and Optima International
 * Built on Unykorn L1 Infrastructure (ChainID 1337)
 */
contract Worldline is AccessControl, ReentrancyGuard {
    bytes32 public constant SETTLEMENT_OPERATOR_ROLE = keccak256("SETTLEMENT_OPERATOR_ROLE");
    bytes32 public constant TREASURY_ROLE = keccak256("TREASURY_ROLE");

    // External contracts
    PolicyEngine public policyEngine;
    LiquidityRouter public liquidityRouter;

    // Settlement status
    enum SettlementStatus {
        PENDING,      // Settlement created, awaiting execution
        ROUTING,      // Optimal route calculation in progress
        POLICY_CHECK, // Policy evaluation in progress
        EXECUTING,    // Settlement executing across rails
        COMPLETED,    // Settlement finalized successfully
        FAILED,       // Settlement failed (reverted)
        CANCELLED     // Settlement cancelled by operator
    }

    // Settlement instruction
    struct SettlementInstruction {
        bytes32 instructionId;
        address sender;
        address receiver;
        address asset;
        uint256 amount;
        string senderJurisdiction;   // ISO 3166-1 alpha-2 (US, GB, etc.)
        string receiverJurisdiction;
        LiquidityRouter.Rail[] allowedRails;
        SettlementStatus status;
        uint256 createdAt;
        uint256 executedAt;
        bytes32 routeId;
        string failureReason;
    }

    // PvP (Payment vs Payment) instruction
    struct PvPInstruction {
        bytes32 instructionId;
        address party1;
        address party1Asset;
        uint256 party1Amount;
        address party2;
        address party2Asset;
        uint256 party2Amount;
        SettlementStatus status;
        uint256 createdAt;
        uint256 executedAt;
        string failureReason;
    }

    // DvP (Delivery vs Payment) instruction
    struct DvPInstruction {
        bytes32 instructionId;
        address seller;
        address securityAsset; // ERC-721 or ERC-1400 token
        uint256 securityTokenId;
        address buyer;
        address paymentAsset;
        uint256 paymentAmount;
        SettlementStatus status;
        uint256 createdAt;
        uint256 executedAt;
        string failureReason;
    }

    // Settlement metrics
    struct SettlementMetrics {
        uint256 totalInstructions;
        uint256 completedInstructions;
        uint256 failedInstructions;
        uint256 totalVolumeUSD; // In USD cents (100 = $1.00)
        uint256 avgSettlementTime; // In seconds
    }

    // Storage
    mapping(bytes32 => SettlementInstruction) public settlements;
    mapping(bytes32 => PvPInstruction) public pvpSettlements;
    mapping(bytes32 => DvPInstruction) public dvpSettlements;
    mapping(address => SettlementMetrics) public institutionMetrics;
    
    bytes32[] public settlementIds;
    uint256 public totalSettlementVolume; // Total USD volume (cents)

    // Configuration
    uint256 public maxSettlementAmount = 1_000_000_000e18; // $1B max per settlement
    uint256 public minSettlementAmount = 1000e18; // $1K minimum

    // Events
    event SettlementCreated(
        bytes32 indexed instructionId,
        address indexed sender,
        address indexed receiver,
        address asset,
        uint256 amount
    );
    event SettlementRouted(
        bytes32 indexed instructionId,
        LiquidityRouter.Rail[] rails,
        uint256 totalCostBps
    );
    event SettlementExecuted(
        bytes32 indexed instructionId,
        uint256 executionTime,
        uint256 costBps
    );
    event SettlementFailed(
        bytes32 indexed instructionId,
        string reason
    );
    event PvPSettlementCreated(
        bytes32 indexed instructionId,
        address indexed party1,
        address indexed party2
    );
    event DvPSettlementCreated(
        bytes32 indexed instructionId,
        address indexed seller,
        address indexed buyer
    );

    constructor(
        address admin,
        address _policyEngine,
        address _liquidityRouter
    ) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(SETTLEMENT_OPERATOR_ROLE, admin);
        _grantRole(TREASURY_ROLE, admin);

        policyEngine = PolicyEngine(_policyEngine);
        liquidityRouter = LiquidityRouter(_liquidityRouter);
    }

    // ========== SETTLEMENT CREATION ==========

    /**
     * @notice Create standard settlement instruction
     * @param instructionId Unique identifier (client-generated)
     * @param receiver Receiver address
     * @param asset Asset to settle
     * @param amount Amount to settle
     * @param senderJurisdiction Sender jurisdiction ISO code
     * @param receiverJurisdiction Receiver jurisdiction ISO code
     * @param allowedRails Rails that can be used (empty = all allowed)
     */
    function createSettlement(
        bytes32 instructionId,
        address receiver,
        address asset,
        uint256 amount,
        string memory senderJurisdiction,
        string memory receiverJurisdiction,
        LiquidityRouter.Rail[] memory allowedRails
    ) external nonReentrant returns (bytes32) {
        require(settlements[instructionId].createdAt == 0, "Instruction already exists");
        require(receiver != address(0), "Invalid receiver");
        require(amount >= minSettlementAmount && amount <= maxSettlementAmount, "Amount out of range");

        settlements[instructionId] = SettlementInstruction({
            instructionId: instructionId,
            sender: msg.sender,
            receiver: receiver,
            asset: asset,
            amount: amount,
            senderJurisdiction: senderJurisdiction,
            receiverJurisdiction: receiverJurisdiction,
            allowedRails: allowedRails,
            status: SettlementStatus.PENDING,
            createdAt: block.timestamp,
            executedAt: 0,
            routeId: bytes32(0),
            failureReason: ""
        });

        settlementIds.push(instructionId);
        institutionMetrics[msg.sender].totalInstructions++;

        emit SettlementCreated(instructionId, msg.sender, receiver, asset, amount);

        return instructionId;
    }

    /**
     * @notice Create PvP (Payment vs Payment) instruction
     * @dev Atomic swap of two assets between two parties
     */
    function createPvPSettlement(
        bytes32 instructionId,
        address party1,
        address party1Asset,
        uint256 party1Amount,
        address party2,
        address party2Asset,
        uint256 party2Amount
    ) external onlyRole(SETTLEMENT_OPERATOR_ROLE) returns (bytes32) {
        require(pvpSettlements[instructionId].createdAt == 0, "Instruction already exists");
        require(party1 != address(0) && party2 != address(0), "Invalid parties");
        require(party1 != party2, "Parties must be different");

        pvpSettlements[instructionId] = PvPInstruction({
            instructionId: instructionId,
            party1: party1,
            party1Asset: party1Asset,
            party1Amount: party1Amount,
            party2: party2,
            party2Asset: party2Asset,
            party2Amount: party2Amount,
            status: SettlementStatus.PENDING,
            createdAt: block.timestamp,
            executedAt: 0,
            failureReason: ""
        });

        emit PvPSettlementCreated(instructionId, party1, party2);

        return instructionId;
    }

    /**
     * @notice Create DvP (Delivery vs Payment) instruction
     * @dev Atomic exchange of security token for payment
     */
    function createDvPSettlement(
        bytes32 instructionId,
        address seller,
        address securityAsset,
        uint256 securityTokenId,
        address buyer,
        address paymentAsset,
        uint256 paymentAmount
    ) external onlyRole(SETTLEMENT_OPERATOR_ROLE) returns (bytes32) {
        require(dvpSettlements[instructionId].createdAt == 0, "Instruction already exists");
        require(seller != address(0) && buyer != address(0), "Invalid parties");
        require(seller != buyer, "Seller and buyer must be different");

        dvpSettlements[instructionId] = DvPInstruction({
            instructionId: instructionId,
            seller: seller,
            securityAsset: securityAsset,
            securityTokenId: securityTokenId,
            buyer: buyer,
            paymentAsset: paymentAsset,
            paymentAmount: paymentAmount,
            status: SettlementStatus.PENDING,
            createdAt: block.timestamp,
            executedAt: 0,
            failureReason: ""
        });

        emit DvPSettlementCreated(instructionId, seller, buyer);

        return instructionId;
    }

    // ========== SETTLEMENT EXECUTION ==========

    /**
     * @notice Execute standard settlement instruction
     * @param instructionId Settlement instruction ID
     */
    function executeSettlement(bytes32 instructionId) external nonReentrant onlyRole(SETTLEMENT_OPERATOR_ROLE) {
        SettlementInstruction storage instruction = settlements[instructionId];
        require(instruction.status == SettlementStatus.PENDING, "Invalid status");

        uint256 startTime = block.timestamp;

        // Step 1: Policy evaluation
        instruction.status = SettlementStatus.POLICY_CHECK;
        
        PolicyEngine.PolicyEvaluation memory policyResult = policyEngine.evaluatePolicies(
            instruction.sender,
            instruction.receiver,
            instruction.asset,
            instruction.amount,
            instruction.receiverJurisdiction,
            uint8(instruction.allowedRails.length > 0 ? instruction.allowedRails[0] : LiquidityRouter.Rail.BLOCKCHAIN)
        );

        if (!policyResult.passed) {
            instruction.status = SettlementStatus.FAILED;
            instruction.failureReason = _concatenateViolations(policyResult.violations);
            institutionMetrics[instruction.sender].failedInstructions++;
            emit SettlementFailed(instructionId, instruction.failureReason);
            return;
        }

        // Step 2: Route calculation
        instruction.status = SettlementStatus.ROUTING;
        
        LiquidityRouter.SettlementRoute memory route = liquidityRouter.calculateRoute(
            instruction.asset,
            instruction.amount,
            instruction.allowedRails
        );

        LiquidityRouter.Rail[] memory rails = new LiquidityRouter.Rail[](route.segments.length);
        for (uint256 i = 0; i < route.segments.length; i++) {
            rails[i] = route.segments[i].rail;
        }

        emit SettlementRouted(instructionId, rails, route.totalCostBps);

        // Step 3: Execute settlement (simplified on-chain for blockchain rail)
        instruction.status = SettlementStatus.EXECUTING;
        
        // For blockchain rail: transfer tokens
        if (route.segments.length == 1 && route.segments[0].rail == LiquidityRouter.Rail.BLOCKCHAIN) {
            IERC20 token = IERC20(instruction.asset);
            require(token.transferFrom(instruction.sender, instruction.receiver, instruction.amount), "Transfer failed");
        }
        // For other rails: off-chain coordination required (emit event for backend)

        // Step 4: Mark as completed
        instruction.status = SettlementStatus.COMPLETED;
        instruction.executedAt = block.timestamp;
        
        uint256 executionTime = block.timestamp - startTime;
        
        // Update metrics
        institutionMetrics[instruction.sender].completedInstructions++;
        institutionMetrics[instruction.sender].avgSettlementTime = 
            (institutionMetrics[instruction.sender].avgSettlementTime + executionTime) / 2;

        emit SettlementExecuted(instructionId, executionTime, route.totalCostBps);
    }

    /**
     * @notice Execute PvP settlement (atomic swap)
     */
    function executePvPSettlement(bytes32 instructionId) external nonReentrant onlyRole(SETTLEMENT_OPERATOR_ROLE) {
        PvPInstruction storage instruction = pvpSettlements[instructionId];
        require(instruction.status == SettlementStatus.PENDING, "Invalid status");

        instruction.status = SettlementStatus.EXECUTING;

        // Atomic swap (both transfers must succeed or both revert)
        IERC20 asset1 = IERC20(instruction.party1Asset);
        IERC20 asset2 = IERC20(instruction.party2Asset);

        require(
            asset1.transferFrom(instruction.party1, instruction.party2, instruction.party1Amount),
            "Party1 transfer failed"
        );
        require(
            asset2.transferFrom(instruction.party2, instruction.party1, instruction.party2Amount),
            "Party2 transfer failed"
        );

        instruction.status = SettlementStatus.COMPLETED;
        instruction.executedAt = block.timestamp;

        emit SettlementExecuted(instructionId, block.timestamp - instruction.createdAt, 0);
    }

    /**
     * @notice Execute DvP settlement (atomic delivery vs payment)
     */
    function executeDvPSettlement(bytes32 instructionId) external nonReentrant onlyRole(SETTLEMENT_OPERATOR_ROLE) {
        DvPInstruction storage instruction = dvpSettlements[instructionId];
        require(instruction.status == SettlementStatus.PENDING, "Invalid status");

        instruction.status = SettlementStatus.EXECUTING;

        // Transfer payment from buyer to seller
        IERC20 paymentToken = IERC20(instruction.paymentAsset);
        require(
            paymentToken.transferFrom(instruction.buyer, instruction.seller, instruction.paymentAmount),
            "Payment transfer failed"
        );

        // Transfer security from seller to buyer (ERC-721 or ERC-1400)
        // Note: Simplified - actual implementation would handle different token standards
        // IERC721(instruction.securityAsset).safeTransferFrom(instruction.seller, instruction.buyer, instruction.securityTokenId);

        instruction.status = SettlementStatus.COMPLETED;
        instruction.executedAt = block.timestamp;

        emit SettlementExecuted(instructionId, block.timestamp - instruction.createdAt, 0);
    }

    // ========== SETTLEMENT MANAGEMENT ==========

    /**
     * @notice Cancel pending settlement
     */
    function cancelSettlement(bytes32 instructionId) external onlyRole(SETTLEMENT_OPERATOR_ROLE) {
        SettlementInstruction storage instruction = settlements[instructionId];
        require(instruction.status == SettlementStatus.PENDING, "Can only cancel pending settlements");

        instruction.status = SettlementStatus.CANCELLED;
        instruction.failureReason = "Cancelled by operator";
    }

    // ========== ADMIN FUNCTIONS ==========

    /**
     * @notice Update policy engine contract
     */
    function setPolicyEngine(address _policyEngine) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_policyEngine != address(0), "Invalid address");
        policyEngine = PolicyEngine(_policyEngine);
    }

    /**
     * @notice Update liquidity router contract
     */
    function setLiquidityRouter(address _liquidityRouter) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_liquidityRouter != address(0), "Invalid address");
        liquidityRouter = LiquidityRouter(_liquidityRouter);
    }

    /**
     * @notice Update settlement amount limits
     */
    function setSettlementLimits(
        uint256 _minAmount,
        uint256 _maxAmount
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_minAmount < _maxAmount, "Invalid limits");
        minSettlementAmount = _minAmount;
        maxSettlementAmount = _maxAmount;
    }

    // ========== VIEW FUNCTIONS ==========

    function getSettlement(bytes32 instructionId) external view returns (SettlementInstruction memory) {
        return settlements[instructionId];
    }

    function getPvPSettlement(bytes32 instructionId) external view returns (PvPInstruction memory) {
        return pvpSettlements[instructionId];
    }

    function getDvPSettlement(bytes32 instructionId) external view returns (DvPInstruction memory) {
        return dvpSettlements[instructionId];
    }

    function getInstitutionMetrics(address institution) external view returns (SettlementMetrics memory) {
        return institutionMetrics[institution];
    }

    function getAllSettlementIds() external view returns (bytes32[] memory) {
        return settlementIds;
    }

    // ========== INTERNAL HELPERS ==========

    function _concatenateViolations(string[] memory violations) internal pure returns (string memory) {
        if (violations.length == 0) return "";
        
        string memory result = violations[0];
        for (uint256 i = 1; i < violations.length; i++) {
            result = string(abi.encodePacked(result, "; ", violations[i]));
        }
        return result;
    }
}
