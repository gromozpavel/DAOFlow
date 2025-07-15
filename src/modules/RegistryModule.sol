// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "../libraries/DataTypes.sol";
import "./RolesModule.sol";

contract RegistryModule is Initializable, UUPSUpgradeable {
    RolesModule public rolesModule;

    uint256[] public proposalIds;
    uint256[] public treasuryActionIds;

    mapping(address => uint256[]) public proposalsByProposer;
    mapping(address => uint256[]) public votesByVoter;
    mapping(address => DataTypes.RoleAssignment[]) public roleAssignments;

    event ProposalRegistered(uint256 indexed proposalId, address indexed proposer, uint256 timestamp);
    event VoteRegistered(uint256 indexed proposalId, address indexed voter, uint256 timestamp);
    event TreasuryActionRegistered(uint256 indexed actionId, address indexed recipient, uint256 timestamp);
    event RoleAssignmentRegistered(address indexed account, bytes32 indexed role, uint256 timestamp);

    constructor() {
        _disableInitializers();
    }

    function initialize(address _rolesModule) external initializer {
        __UUPSUpgradeable_init();
        rolesModule = RolesModule(_rolesModule);
    }

    function registerProposal(uint256 proposalId, address proposer) external {
        require(
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender) ||
            msg.sender == proposer,
            "Unauthorized"
        );

        proposalIds.push(proposalId);
        proposalsByProposer[proposer].push(proposalId);

        emit ProposalRegistered(proposalId, proposer, block.timestamp);
    }

    function registerVote(uint256 proposalId, address voter) external {
        require(
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender) ||
            msg.sender == voter,
            "Unauthorized"
        );

        votesByVoter[voter].push(proposalId);

        emit VoteRegistered(proposalId, voter, block.timestamp);
    }

    function registerTreasuryAction(uint256 actionId, address recipient) external {
        require(
            rolesModule.hasRole(rolesModule.EXECUTOR_ROLE(), msg.sender),
            "Not an executor"
        );

        treasuryActionIds.push(actionId);

        emit TreasuryActionRegistered(actionId, recipient, block.timestamp);
    }

    function registerRoleAssignment(address account, bytes32 role) external {
        require(
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender),
            "Not an admin"
        );

        roleAssignments[account].push(DataTypes.RoleAssignment({
            account: account,
            role: role,
            timestamp: block.timestamp
        }));

        emit RoleAssignmentRegistered(account, role, block.timestamp);
    }

    function getAllProposals() external view returns (uint256[] memory) {
        return proposalIds;
    }

    function getProposalsByProposer(address proposer) external view returns (uint256[] memory) {
        return proposalsByProposer[proposer];
    }

    function getVotesByVoter(address voter) external view returns (uint256[] memory) {
        return votesByVoter[voter];
    }

    function getAllTreasuryActions() external view returns (uint256[] memory) {
        return treasuryActionIds;
    }

    function getRoleAssignments(address account) external view returns (DataTypes.RoleAssignment[] memory) {
        return roleAssignments[account];
    }

    function _authorizeUpgrade(address newImplementation) internal override {
        require(
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender),
            "Not an admin"
        );
    }
}
