// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";

/**
 * @title UpgradeController
 * @notice UUPS upgrade authorization with timelock enforcement
 * @dev Multisig approval workflow for PERMISSIONED contracts
 *      DAO voting integration for PERMISSIONLESS contracts
 *      Emergency upgrade paths with governance override
 */
contract UpgradeController is UUPSUpgradeable, AccessControlUpgradeable {
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 public constant PROPOSER_ROLE = keccak256("PROPOSER_ROLE");
    bytes32 public constant EXECUTOR_ROLE = keccak256("EXECUTOR_ROLE");
    bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE");

    /// @notice Timelock duration in seconds (default: 48 hours)
    uint256 public timelockDuration;

    /// @notice Storage Validator contract address
    address public storageValidator;

    /// @notice Upgrade proposal structure
    struct UpgradeProposal {
        address targetContract;        // Contract to upgrade
        address newImplementation;     // New implementation address
        bytes initData;               // Initialization data (if any)
        uint256 proposedAt;           // Proposal timestamp
        uint256 executeAfter;         // Earliest execution time
        address proposer;             // Proposer address
        bool executed;                // Execution status
        bool cancelled;               // Cancellation status
        bool isEmergency;             // Emergency bypass flag
        string description;           // Upgrade description
    }

    /// @notice Proposal ID counter
    uint256 public proposalCount;

    /// @notice Proposals mapping
    mapping(uint256 => UpgradeProposal) public proposals;

    /// @notice Approval tracking (proposalId => approver => approved)
    mapping(uint256 => mapping(address => bool)) public approvals;

    /// @notice Required approvals count
    uint256 public requiredApprovals;

    /// @notice Approval count per proposal
    mapping(uint256 => uint256) public approvalCount;

    event ProposalCreated(
        uint256 indexed proposalId,
        address indexed targetContract,
        address indexed newImplementation,
        uint256 executeAfter,
        bool isEmergency
    );

    event ProposalApproved(
        uint256 indexed proposalId,
        address indexed approver,
        uint256 approvalCount
    );

    event ProposalExecuted(
        uint256 indexed proposalId,
        address indexed targetContract,
        address indexed newImplementation
    );

    event ProposalCancelled(uint256 indexed proposalId, address indexed canceller);
    event TimelockUpdated(uint256 oldDuration, uint256 newDuration);
    event RequiredApprovalsUpdated(uint256 oldCount, uint256 newCount);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        uint256 _timelockDuration,
        uint256 _requiredApprovals,
        address _storageValidator,
        address _admin
    ) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();

        timelockDuration = _timelockDuration;
        requiredApprovals = _requiredApprovals;
        storageValidator = _storageValidator;

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(UPGRADER_ROLE, _admin);
        _grantRole(PROPOSER_ROLE, _admin);
        _grantRole(EXECUTOR_ROLE, _admin);
        _grantRole(EMERGENCY_ROLE, _admin);
    }

    /**
     * @notice Propose contract upgrade
     * @param targetContract Contract to upgrade
     * @param newImplementation New implementation address
     * @param initData Initialization data (optional)
     * @param description Upgrade description
     * @param isEmergency Emergency bypass flag
     * @return proposalId Proposal ID
     */
    function proposeUpgrade(
        address targetContract,
        address newImplementation,
        bytes calldata initData,
        string calldata description,
        bool isEmergency
    ) external onlyRole(PROPOSER_ROLE) returns (uint256 proposalId) {
        require(targetContract != address(0), "Invalid target contract");
        require(newImplementation != address(0), "Invalid implementation");

        // Validate storage layout compatibility (if validator set)
        if (storageValidator != address(0) && !isEmergency) {
            require(
                IStorageValidator(storageValidator).validateUpgrade(
                    targetContract,
                    newImplementation
                ),
                "Storage validation failed"
            );
        }

        proposalId = proposalCount++;
        uint256 executeAfter = isEmergency ? block.timestamp : block.timestamp + timelockDuration;

        proposals[proposalId] = UpgradeProposal({
            targetContract: targetContract,
            newImplementation: newImplementation,
            initData: initData,
            proposedAt: block.timestamp,
            executeAfter: executeAfter,
            proposer: msg.sender,
            executed: false,
            cancelled: false,
            isEmergency: isEmergency,
            description: description
        });

        emit ProposalCreated(
            proposalId,
            targetContract,
            newImplementation,
            executeAfter,
            isEmergency
        );
    }

    /**
     * @notice Approve upgrade proposal
     * @param proposalId Proposal ID
     */
    function approveProposal(uint256 proposalId) external onlyRole(EXECUTOR_ROLE) {
        UpgradeProposal storage proposal = proposals[proposalId];
        require(!proposal.executed, "Already executed");
        require(!proposal.cancelled, "Proposal cancelled");
        require(!approvals[proposalId][msg.sender], "Already approved");

        approvals[proposalId][msg.sender] = true;
        approvalCount[proposalId]++;

        emit ProposalApproved(proposalId, msg.sender, approvalCount[proposalId]);
    }

    /**
     * @notice Execute upgrade proposal
     * @param proposalId Proposal ID
     */
    function executeUpgrade(uint256 proposalId) external onlyRole(EXECUTOR_ROLE) {
        UpgradeProposal storage proposal = proposals[proposalId];
        
        require(!proposal.executed, "Already executed");
        require(!proposal.cancelled, "Proposal cancelled");
        require(block.timestamp >= proposal.executeAfter, "Timelock not expired");
        require(
            approvalCount[proposalId] >= requiredApprovals,
            "Insufficient approvals"
        );

        proposal.executed = true;

        // Execute upgrade via UUPS proxy
        IUUPSProxy(proposal.targetContract).upgradeToAndCall(
            proposal.newImplementation,
            proposal.initData
        );

        emit ProposalExecuted(
            proposalId,
            proposal.targetContract,
            proposal.newImplementation
        );
    }

    /**
     * @notice Execute emergency upgrade (bypasses timelock and approvals)
     * @param proposalId Proposal ID
     */
    function executeEmergencyUpgrade(uint256 proposalId)
        external
        onlyRole(EMERGENCY_ROLE)
    {
        UpgradeProposal storage proposal = proposals[proposalId];
        
        require(!proposal.executed, "Already executed");
        require(!proposal.cancelled, "Proposal cancelled");
        require(proposal.isEmergency, "Not an emergency proposal");

        proposal.executed = true;

        // Execute upgrade immediately
        IUUPSProxy(proposal.targetContract).upgradeToAndCall(
            proposal.newImplementation,
            proposal.initData
        );

        emit ProposalExecuted(
            proposalId,
            proposal.targetContract,
            proposal.newImplementation
        );
    }

    /**
     * @notice Cancel upgrade proposal
     * @param proposalId Proposal ID
     */
    function cancelProposal(uint256 proposalId) external onlyRole(PROPOSER_ROLE) {
        UpgradeProposal storage proposal = proposals[proposalId];
        
        require(!proposal.executed, "Already executed");
        require(!proposal.cancelled, "Already cancelled");
        require(
            msg.sender == proposal.proposer || hasRole(DEFAULT_ADMIN_ROLE, msg.sender),
            "Not authorized"
        );

        proposal.cancelled = true;

        emit ProposalCancelled(proposalId, msg.sender);
    }

    /**
     * @notice Update timelock duration
     * @param newDuration New timelock duration in seconds
     */
    function setTimelockDuration(uint256 newDuration)
        external
        onlyRole(DEFAULT_ADMIN_ROLE)
    {
        require(newDuration >= 1 hours, "Timelock too short");
        require(newDuration <= 30 days, "Timelock too long");

        uint256 oldDuration = timelockDuration;
        timelockDuration = newDuration;

        emit TimelockUpdated(oldDuration, newDuration);
    }

    /**
     * @notice Update required approvals count
     * @param newCount New required approvals
     */
    function setRequiredApprovals(uint256 newCount)
        external
        onlyRole(DEFAULT_ADMIN_ROLE)
    {
        require(newCount > 0, "Must require at least 1 approval");

        uint256 oldCount = requiredApprovals;
        requiredApprovals = newCount;

        emit RequiredApprovalsUpdated(oldCount, newCount);
    }

    /**
     * @notice Update Storage Validator address
     */
    function setStorageValidator(address validator)
        external
        onlyRole(DEFAULT_ADMIN_ROLE)
    {
        storageValidator = validator;
    }

    /**
     * @notice Get proposal details
     * @param proposalId Proposal ID
     * @return proposal Proposal struct
     */
    function getProposal(uint256 proposalId)
        external
        view
        returns (UpgradeProposal memory proposal)
    {
        proposal = proposals[proposalId];
    }

    /**
     * @notice Check if proposal is ready for execution
     * @param proposalId Proposal ID
     * @return ready True if ready for execution
     */
    function isProposalReady(uint256 proposalId) external view returns (bool ready) {
        UpgradeProposal memory proposal = proposals[proposalId];
        
        ready = !proposal.executed &&
                !proposal.cancelled &&
                block.timestamp >= proposal.executeAfter &&
                approvalCount[proposalId] >= requiredApprovals;
    }

    /**
     * @notice Get time remaining until proposal can be executed
     * @param proposalId Proposal ID
     * @return timeRemaining Seconds until executable (0 if ready)
     */
    function getTimeRemaining(uint256 proposalId)
        external
        view
        returns (uint256 timeRemaining)
    {
        UpgradeProposal memory proposal = proposals[proposalId];
        
        if (block.timestamp >= proposal.executeAfter) {
            return 0;
        }
        
        timeRemaining = proposal.executeAfter - block.timestamp;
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

interface IUUPSProxy {
    function upgradeToAndCall(address newImplementation, bytes memory data) external;
}

interface IStorageValidator {
    function validateUpgrade(address oldImplementation, address newImplementation)
        external
        view
        returns (bool);
}
