// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

library DataTypes {
    enum ProposalState {
        Pending,
        Active,
        Canceled,
        Defeated,
        Succeeded,
        Queued,
        Executed
    }

    enum ProposalType {
        Treasury,
        RoleChange,
        ParameterUpdate,
        Upgrade
    }

    enum VoteType {
        Against,
        For,
        Abstain
    }

    struct Proposal {
        uint256 id;
        address proposer;
        ProposalType proposalType;
        ProposalState state;
        uint256 votingPower;
        uint256 forVotes;
        uint256 againstVotes;
        uint256 abstainVotes;
        uint256 startBlock;
        uint256 endBlock;
        uint256 executionDelay;
        uint256 eta;
        bytes data;
        string description;
    }

    struct Vote {
        bool hasVoted;
        VoteType support;
        uint256 weight;
    }

    struct TreasuryAction {
        uint256 id;
        address recipient;
        uint256 amount;
        bool executed;
        uint256 timestamp;
        string description;
    }

    struct RoleAssignment {
        address account;
        bytes32 role;
        uint256 timestamp;
    }

    struct GovernanceParams {
        uint256 votingDelay;
        uint256 votingPeriod;
        uint256 executionDelay;
        uint256 proposalThreshold;
        uint256 quorumNumerator;
    }
}
