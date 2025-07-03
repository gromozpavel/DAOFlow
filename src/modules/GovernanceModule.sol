// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "../libraries/DataTypes.sol";
import "./RolesModule.sol";

contract GovernanceModule is Initializable, ReentrancyGuardUpgradeable, UUPSUpgradeable {
    RolesModule public rolesModule;

    uint256 public proposalCount;
    mapping(uint256 => DataTypes.Proposal) public proposals;
    mapping(uint256 => mapping(address => DataTypes.Vote)) public votes;

    DataTypes.GovernanceParams public params;

    event ProposalCreated(
        uint256 indexed proposalId,
        address indexed proposer,
        DataTypes.ProposalType proposalType,
        string description
    );
    event VoteCast(
        uint256 indexed proposalId,
        address indexed voter,
        DataTypes.VoteType support,
        uint256 weight
    );
    event ProposalQueued(uint256 indexed proposalId, uint256 eta);
    event ProposalExecuted(uint256 indexed proposalId);
    event ProposalCanceled(uint256 indexed proposalId);

    constructor() {
        _disableInitializers();
    }

    function initialize(
        address _rolesModule,
        uint256 _votingDelay,
        uint256 _votingPeriod,
        uint256 _executionDelay,
        uint256 _proposalThreshold,
        uint256 _quorumNumerator
    ) external initializer {
        __ReentrancyGuard_init();
        __UUPSUpgradeable_init();

        rolesModule = RolesModule(_rolesModule);
        params = DataTypes.GovernanceParams({
            votingDelay: _votingDelay,
            votingPeriod: _votingPeriod,
            executionDelay: _executionDelay,
            proposalThreshold: _proposalThreshold,
            quorumNumerator: _quorumNumerator
        });
    }

    function createProposal(
        DataTypes.ProposalType proposalType,
        bytes memory data,
        string memory description
    ) external returns (uint256) {
        require(
            rolesModule.hasRole(rolesModule.PROPOSER_ROLE(), msg.sender),
            "Not a proposer"
        );
        require(
            rolesModule.getVotingPower(msg.sender) >= params.proposalThreshold,
            "Below threshold"
        );

        uint256 proposalId = ++proposalCount;
        uint256 startBlock = block.number + params.votingDelay;
        uint256 endBlock = startBlock + params.votingPeriod;

        proposals[proposalId] = DataTypes.Proposal({
            id: proposalId,
            proposer: msg.sender,
            proposalType: proposalType,
            state: DataTypes.ProposalState.Pending,
            votingPower: rolesModule.getVotingPower(msg.sender),
            forVotes: 0,
            againstVotes: 0,
            abstainVotes: 0,
            startBlock: startBlock,
            endBlock: endBlock,
            executionDelay: params.executionDelay,
            eta: 0,
            data: data,
            description: description
        });

        emit ProposalCreated(proposalId, msg.sender, proposalType, description);
        return proposalId;
    }

    function castVote(uint256 proposalId, DataTypes.VoteType support) external nonReentrant {
        require(
            rolesModule.hasRole(rolesModule.VOTER_ROLE(), msg.sender),
            "Not a voter"
        );

        DataTypes.Proposal storage proposal = proposals[proposalId];
        require(proposal.id != 0, "Proposal does not exist");
        require(block.number >= proposal.startBlock, "Voting not started");
        require(block.number <= proposal.endBlock, "Voting ended");
        require(!votes[proposalId][msg.sender].hasVoted, "Already voted");

        if (proposal.state == DataTypes.ProposalState.Pending) {
            proposal.state = DataTypes.ProposalState.Active;
        }

        uint256 weight = rolesModule.getVotingPower(msg.sender);
        require(weight > 0, "No voting power");

        votes[proposalId][msg.sender] = DataTypes.Vote({
            hasVoted: true,
            support: support,
            weight: weight
        });

        if (support == DataTypes.VoteType.For) {
            proposal.forVotes += weight;
        } else if (support == DataTypes.VoteType.Against) {
            proposal.againstVotes += weight;
        } else {
            proposal.abstainVotes += weight;
        }

        emit VoteCast(proposalId, msg.sender, support, weight);
    }

    function queueProposal(uint256 proposalId) external {
        DataTypes.Proposal storage proposal = proposals[proposalId];
        require(proposal.id != 0, "Proposal does not exist");
        require(block.number > proposal.endBlock, "Voting not ended");
        require(
            proposal.state == DataTypes.ProposalState.Active,
            "Invalid state"
        );

        uint256 totalVotes = proposal.forVotes + proposal.againstVotes + proposal.abstainVotes;
        uint256 quorum = (totalVotes * params.quorumNumerator) / 100;

        if (proposal.forVotes >= quorum && proposal.forVotes > proposal.againstVotes) {
            proposal.state = DataTypes.ProposalState.Succeeded;
            proposal.eta = block.timestamp + proposal.executionDelay;
            proposal.state = DataTypes.ProposalState.Queued;
            emit ProposalQueued(proposalId, proposal.eta);
        } else {
            proposal.state = DataTypes.ProposalState.Defeated;
        }
    }

    function executeProposal(uint256 proposalId) external {
        require(
            rolesModule.hasRole(rolesModule.EXECUTOR_ROLE(), msg.sender),
            "Not an executor"
        );

        DataTypes.Proposal storage proposal = proposals[proposalId];
        require(proposal.state == DataTypes.ProposalState.Queued, "Not queued");
        require(block.timestamp >= proposal.eta, "Execution delay not met");

        proposal.state = DataTypes.ProposalState.Executed;
        emit ProposalExecuted(proposalId);
    }

    function cancelProposal(uint256 proposalId) external {
        DataTypes.Proposal storage proposal = proposals[proposalId];
        require(
            msg.sender == proposal.proposer ||
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender),
            "Unauthorized"
        );
        require(
            proposal.state == DataTypes.ProposalState.Pending ||
            proposal.state == DataTypes.ProposalState.Active,
            "Cannot cancel"
        );

        proposal.state = DataTypes.ProposalState.Canceled;
        emit ProposalCanceled(proposalId);
    }

    function getProposal(uint256 proposalId) external view returns (DataTypes.Proposal memory) {
        return proposals[proposalId];
    }

    function getVote(uint256 proposalId, address voter) external view returns (DataTypes.Vote memory) {
        return votes[proposalId][voter];
    }

    function updateGovernanceParams(
        uint256 _votingDelay,
        uint256 _votingPeriod,
        uint256 _executionDelay,
        uint256 _proposalThreshold,
        uint256 _quorumNumerator
    ) external {
        require(
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender),
            "Not an admin"
        );

        params = DataTypes.GovernanceParams({
            votingDelay: _votingDelay,
            votingPeriod: _votingPeriod,
            executionDelay: _executionDelay,
            proposalThreshold: _proposalThreshold,
            quorumNumerator: _quorumNumerator
        });
    }

    function _authorizeUpgrade(address newImplementation) internal override {
        require(
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender),
            "Not an admin"
        );
    }
}
