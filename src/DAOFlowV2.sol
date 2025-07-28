// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "./modules/RolesModule.sol";
import "./modules/GovernanceModule.sol";
import "./modules/TreasuryModule.sol";
import "./modules/RegistryModule.sol";
import "./libraries/DataTypes.sol";

contract DAOFlowV2 is Initializable, ReentrancyGuardUpgradeable, UUPSUpgradeable {
    RolesModule public rolesModule;
    GovernanceModule public governanceModule;
    TreasuryModule public treasuryModule;
    RegistryModule public registryModule;

    string public name;
    uint256 public version;

    mapping(address => uint256) public memberReputation;
    uint256 public totalReputation;

    event DAOFlowInitialized(string name, uint256 version);
    event ModulesConfigured(
        address rolesModule,
        address governanceModule,
        address treasuryModule,
        address registryModule
    );
    event ProposalExecutionTriggered(uint256 indexed proposalId, bool success);
    event ReputationAwarded(address indexed member, uint256 amount);
    event ReputationSlashed(address indexed member, uint256 amount);

    constructor() {
        _disableInitializers();
    }

    function initializeV2() external reinitializer(2) {
        version = 2;
        totalReputation = 0;
    }

    function createAndRegisterProposal(
        DataTypes.ProposalType proposalType,
        bytes memory data,
        string memory description
    ) external returns (uint256) {
        uint256 proposalId = governanceModule.createProposal(proposalType, data, description);
        registryModule.registerProposal(proposalId, msg.sender);

        memberReputation[msg.sender] += 10;
        totalReputation += 10;
        emit ReputationAwarded(msg.sender, 10);

        return proposalId;
    }

    function castVoteAndRegister(uint256 proposalId, DataTypes.VoteType support) external {
        governanceModule.castVote(proposalId, support);
        registryModule.registerVote(proposalId, msg.sender);

        memberReputation[msg.sender] += 1;
        totalReputation += 1;
        emit ReputationAwarded(msg.sender, 1);
    }

    function executeProposalWithAction(uint256 proposalId) external nonReentrant {
        DataTypes.Proposal memory proposal = governanceModule.getProposal(proposalId);
        require(proposal.state == DataTypes.ProposalState.Queued, "Not queued");

        governanceModule.executeProposal(proposalId);

        bool success = false;
        if (proposal.proposalType == DataTypes.ProposalType.Treasury) {
            (address recipient, uint256 amount, string memory desc) = abi.decode(
                proposal.data,
                (address, uint256, string)
            );
            uint256 actionId = treasuryModule.createTreasuryAction(recipient, amount, desc);
            treasuryModule.executeTreasuryAction(actionId);
            registryModule.registerTreasuryAction(actionId, recipient);
            success = true;
        } else if (proposal.proposalType == DataTypes.ProposalType.RoleChange) {
            (address account, bytes32 role, bool grant) = abi.decode(
                proposal.data,
                (address, bytes32, bool)
            );
            if (grant) {
                rolesModule.grantRoleWithPower(role, account, 100000e18);
            } else {
                rolesModule.revokeRoleFromAccount(role, account);
            }
            registryModule.registerRoleAssignment(account, role);
            success = true;
        } else if (proposal.proposalType == DataTypes.ProposalType.ParameterUpdate) {
            (
                uint256 votingDelay,
                uint256 votingPeriod,
                uint256 executionDelay,
                uint256 proposalThreshold,
                uint256 quorumNumerator
            ) = abi.decode(proposal.data, (uint256, uint256, uint256, uint256, uint256));
            governanceModule.updateGovernanceParams(
                votingDelay,
                votingPeriod,
                executionDelay,
                proposalThreshold,
                quorumNumerator
            );
            success = true;
        }

        if (success) {
            memberReputation[proposal.proposer] += 50;
            totalReputation += 50;
            emit ReputationAwarded(proposal.proposer, 50);
        }

        emit ProposalExecutionTriggered(proposalId, success);
    }

    function slashReputation(address member, uint256 amount) external {
        require(
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender),
            "Not an admin"
        );
        require(memberReputation[member] >= amount, "Insufficient reputation");

        memberReputation[member] -= amount;
        totalReputation -= amount;

        emit ReputationSlashed(member, amount);
    }

    function getReputation(address member) external view returns (uint256) {
        return memberReputation[member];
    }

    function getModules() external view returns (address, address, address, address) {
        return (
            address(rolesModule),
            address(governanceModule),
            address(treasuryModule),
            address(registryModule)
        );
    }

    function _authorizeUpgrade(address newImplementation) internal override {
        require(
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender),
            "Not an admin"
        );
    }
}
