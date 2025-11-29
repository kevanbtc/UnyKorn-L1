// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";

/**
 * @title GovHub
 * @notice Aggregates governance across hybrid PERMISSIONED/PERMISSIONLESS system
 * @dev Routes multisig votes for institutional Spokes
 *      Routes DAO votes for permissionless Spokes
 *      Unified governance interface
 */
contract GovHub is UUPSUpgradeable, AccessControlUpgradeable {
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 public constant PROPOSER_ROLE = keccak256("PROPOSER_ROLE");
    bytes32 public constant MULTISIG_ROLE = keccak256("MULTISIG_ROLE");
    bytes32 public constant DAO_ADMIN_ROLE = keccak256("DAO_ADMIN_ROLE");

    enum ProposalType {
        PARAMETER_CHANGE,
        CONTRACT_UPGRADE,
        EMERGENCY_ACTION,
        SPOKE_CONFIGURATION,
        HUB_CONFIGURATION
    }

    enum ProposalStatus {
        PENDING,
        ACTIVE,
        CANCELLED,
        DEFEATED,
        SUCCEEDED,
        QUEUED,
        EXECUTED
    }

    enum GovernanceMode {
        MULTISIG,     // Institutional (PERMISSIONED)
        DAO_VOTING    // Permissionless
    }

    struct Proposal {
        uint256 id;
        address proposer;
        ProposalType proposalType;
        GovernanceMode governanceMode;
        address[] targets;
        uint256[] values;
        bytes[] calldatas;
        string description;
        uint256 createdAt;
        uint256 votingStarts;
        uint256 votingEnds;
        uint256 executionDelay;
        ProposalStatus status;
        uint256 forVotes;
        uint256 againstVotes;
        uint256 abstainVotes;
    }

    /// @notice Proposal counter
    uint256 public proposalCount;

    /// @notice All proposals
    mapping(uint256 => Proposal) public proposals;

    /// @notice Vote tracking (proposalId => voter => hasVoted)
    mapping(uint256 => mapping(address => bool)) public hasVoted;

    /// @notice Vote choice (proposalId => voter => choice)
    /// @dev 0 = Against, 1 = For, 2 = Abstain
    mapping(uint256 => mapping(address => uint8)) public voteChoice;

    /// @notice Voting power per address (for DAO mode)
    mapping(address => uint256) public votingPower;

    /// @notice Total voting power (for DAO mode)
    uint256 public totalVotingPower;

    /// @notice Multisig signers
    mapping(address => bool) public multisigSigners;
    uint256 public multisigSignerCount;
    uint256 public multisigThreshold;

    /// @notice Voting parameters
    uint256 public votingDelay;      // Delay before voting starts
    uint256 public votingPeriod;     // Duration of voting
    uint256 public executionDelay;   // Delay before execution after success
    uint256 public proposalThreshold; // Minimum voting power to propose (DAO mode)
    uint256 public quorumThreshold;  // Minimum votes required (DAO mode, basis points)

    event ProposalCreated(
        uint256 indexed proposalId,
        address indexed proposer,
        ProposalType proposalType,
        GovernanceMode mode,
        uint256 votingStarts,
        uint256 votingEnds
    );

    event VoteCast(
        uint256 indexed proposalId,
        address indexed voter,
        uint8 choice,
        uint256 weight
    );

    event ProposalExecuted(uint256 indexed proposalId);
    event ProposalCancelled(uint256 indexed proposalId);
    event MultisigSignerAdded(address indexed signer);
    event MultisigSignerRemoved(address indexed signer);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address _admin,
        uint256 _votingDelay,
        uint256 _votingPeriod,
        uint256 _executionDelay,
        uint256 _multisigThreshold
    ) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();

        votingDelay = _votingDelay;
        votingPeriod = _votingPeriod;
        executionDelay = _executionDelay;
        multisigThreshold = _multisigThreshold;
        quorumThreshold = 400; // 4% default
        proposalThreshold = 10000e18; // 10,000 tokens default

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(UPGRADER_ROLE, _admin);
        _grantRole(PROPOSER_ROLE, _admin);
        _grantRole(DAO_ADMIN_ROLE, _admin);
    }

    /**
     * @notice Submit governance proposal
     * @param targets Target contract addresses
     * @param values ETH values to send
     * @param calldatas Function call data
     * @param description Proposal description
     * @param proposalType Type of proposal
     * @param governanceMode Multisig or DAO voting
     * @return proposalId Proposal ID
     */
    function submitProposal(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata calldatas,
        string calldata description,
        ProposalType proposalType,
        GovernanceMode governanceMode
    ) external returns (uint256 proposalId) {
        require(targets.length == values.length, "Length mismatch: values");
        require(targets.length == calldatas.length, "Length mismatch: calldatas");
        require(targets.length > 0, "Empty proposal");

        // Check proposer authorization
        if (governanceMode == GovernanceMode.MULTISIG) {
            require(
                hasRole(PROPOSER_ROLE, msg.sender) || multisigSigners[msg.sender],
                "Not authorized: multisig"
            );
        } else {
            require(
                votingPower[msg.sender] >= proposalThreshold,
                "Insufficient voting power"
            );
        }

        proposalId = proposalCount++;
        uint256 votingStarts = block.timestamp + votingDelay;
        uint256 votingEnds = votingStarts + votingPeriod;

        proposals[proposalId] = Proposal({
            id: proposalId,
            proposer: msg.sender,
            proposalType: proposalType,
            governanceMode: governanceMode,
            targets: targets,
            values: values,
            calldatas: calldatas,
            description: description,
            createdAt: block.timestamp,
            votingStarts: votingStarts,
            votingEnds: votingEnds,
            executionDelay: executionDelay,
            status: ProposalStatus.PENDING,
            forVotes: 0,
            againstVotes: 0,
            abstainVotes: 0
        });

        emit ProposalCreated(
            proposalId,
            msg.sender,
            proposalType,
            governanceMode,
            votingStarts,
            votingEnds
        );
    }

    /**
     * @notice Cast vote on proposal
     * @param proposalId Proposal ID
     * @param choice Vote choice (0=Against, 1=For, 2=Abstain)
     */
    function vote(uint256 proposalId, uint8 choice) external {
        Proposal storage proposal = proposals[proposalId];
        
        require(proposal.status == ProposalStatus.PENDING || proposal.status == ProposalStatus.ACTIVE, "Voting closed");
        require(block.timestamp >= proposal.votingStarts, "Voting not started");
        require(block.timestamp <= proposal.votingEnds, "Voting ended");
        require(!hasVoted[proposalId][msg.sender], "Already voted");
        require(choice <= 2, "Invalid choice");

        // Update status to ACTIVE if still PENDING
        if (proposal.status == ProposalStatus.PENDING) {
            proposal.status = ProposalStatus.ACTIVE;
        }

        uint256 weight;

        if (proposal.governanceMode == GovernanceMode.MULTISIG) {
            require(multisigSigners[msg.sender], "Not a multisig signer");
            weight = 1; // Each signer has 1 vote
        } else {
            weight = votingPower[msg.sender];
            require(weight > 0, "No voting power");
        }

        hasVoted[proposalId][msg.sender] = true;
        voteChoice[proposalId][msg.sender] = choice;

        if (choice == 0) {
            proposal.againstVotes += weight;
        } else if (choice == 1) {
            proposal.forVotes += weight;
        } else {
            proposal.abstainVotes += weight;
        }

        emit VoteCast(proposalId, msg.sender, choice, weight);
    }

    /**
     * @notice Execute approved proposal
     * @param proposalId Proposal ID
     */
    function execute(uint256 proposalId) external {
        Proposal storage proposal = proposals[proposalId];
        
        require(proposal.status == ProposalStatus.QUEUED || proposal.status == ProposalStatus.ACTIVE, "Not executable");
        require(block.timestamp > proposal.votingEnds, "Voting ongoing");

        // Check if proposal succeeded
        bool succeeded;
        
        if (proposal.governanceMode == GovernanceMode.MULTISIG) {
            succeeded = proposal.forVotes >= multisigThreshold;
        } else {
            // DAO: Check quorum and majority
            uint256 totalVotes = proposal.forVotes + proposal.againstVotes + proposal.abstainVotes;
            uint256 quorum = (totalVotingPower * quorumThreshold) / 10000;
            
            succeeded = totalVotes >= quorum && proposal.forVotes > proposal.againstVotes;
        }

        require(succeeded, "Proposal failed");

        // Check execution delay
        if (proposal.status == ProposalStatus.ACTIVE) {
            proposal.status = ProposalStatus.SUCCEEDED;
            proposal.status = ProposalStatus.QUEUED;
        }

        require(
            block.timestamp >= proposal.votingEnds + proposal.executionDelay,
            "Execution delay not met"
        );

        proposal.status = ProposalStatus.EXECUTED;

        // Execute all calls
        for (uint256 i = 0; i < proposal.targets.length; i++) {
            (bool success, ) = proposal.targets[i].call{value: proposal.values[i]}(
                proposal.calldatas[i]
            );
            require(success, "Execution failed");
        }

        emit ProposalExecuted(proposalId);
    }

    /**
     * @notice Cancel proposal
     * @param proposalId Proposal ID
     */
    function cancel(uint256 proposalId) external {
        Proposal storage proposal = proposals[proposalId];
        
        require(
            proposal.status != ProposalStatus.EXECUTED &&
            proposal.status != ProposalStatus.CANCELLED,
            "Cannot cancel"
        );

        require(
            msg.sender == proposal.proposer || hasRole(DEFAULT_ADMIN_ROLE, msg.sender),
            "Not authorized"
        );

        proposal.status = ProposalStatus.CANCELLED;

        emit ProposalCancelled(proposalId);
    }

    /**
     * @notice Add multisig signer
     * @param signer Signer address
     */
    function addMultisigSigner(address signer) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(!multisigSigners[signer], "Already signer");
        
        multisigSigners[signer] = true;
        multisigSignerCount++;

        emit MultisigSignerAdded(signer);
    }

    /**
     * @notice Remove multisig signer
     * @param signer Signer address
     */
    function removeMultisigSigner(address signer) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(multisigSigners[signer], "Not a signer");
        require(multisigSignerCount > multisigThreshold, "Would break threshold");
        
        multisigSigners[signer] = false;
        multisigSignerCount--;

        emit MultisigSignerRemoved(signer);
    }

    /**
     * @notice Set voting power (DAO mode)
     * @param account Account address
     * @param power Voting power
     */
    function setVotingPower(address account, uint256 power)
        external
        onlyRole(DAO_ADMIN_ROLE)
    {
        uint256 oldPower = votingPower[account];
        votingPower[account] = power;

        if (power > oldPower) {
            totalVotingPower += (power - oldPower);
        } else {
            totalVotingPower -= (oldPower - power);
        }
    }

    /**
     * @notice Delegate voting power
     * @param delegatee Address to delegate to
     */
    function delegate(address delegatee) external {
        uint256 power = votingPower[msg.sender];
        require(power > 0, "No voting power");

        votingPower[msg.sender] = 0;
        votingPower[delegatee] += power;
    }

    /**
     * @notice Get proposal details
     * @param proposalId Proposal ID
     * @return proposal Proposal struct
     */
    function getProposal(uint256 proposalId)
        external
        view
        returns (Proposal memory proposal)
    {
        proposal = proposals[proposalId];
    }

    /**
     * @notice Get proposal status
     * @param proposalId Proposal ID
     * @return status Current status
     */
    function getProposalStatus(uint256 proposalId)
        external
        view
        returns (ProposalStatus status)
    {
        status = proposals[proposalId].status;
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
