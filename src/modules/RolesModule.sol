// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "../libraries/DataTypes.sol";

contract RolesModule is Initializable, AccessControlUpgradeable, UUPSUpgradeable {
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant PROPOSER_ROLE = keccak256("PROPOSER_ROLE");
    bytes32 public constant VOTER_ROLE = keccak256("VOTER_ROLE");
    bytes32 public constant EXECUTOR_ROLE = keccak256("EXECUTOR_ROLE");

    mapping(address => mapping(address => uint256)) public votingPowerDelegation;
    mapping(address => uint256) public votingPower;

    event RoleGrantedWithPower(bytes32 indexed role, address indexed account, uint256 power);
    event RoleRevokedFromAccount(bytes32 indexed role, address indexed account);
    event VotingPowerDelegated(address indexed delegator, address indexed delegatee, uint256 amount);
    event VotingPowerRevoked(address indexed delegator, address indexed delegatee);

    constructor() {
        _disableInitializers();
    }

    function initialize(address admin) external initializer {
        __AccessControl_init();
        __UUPSUpgradeable_init();

        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ADMIN_ROLE, admin);
        votingPower[admin] = 1000000e18;
    }

    function grantRoleWithPower(
        bytes32 role,
        address account,
        uint256 power
    ) external onlyRole(ADMIN_ROLE) {
        _grantRole(role, account);
        if (role == VOTER_ROLE) {
            votingPower[account] = power;
        }
        emit RoleGrantedWithPower(role, account, power);
    }

    function revokeRoleFromAccount(bytes32 role, address account) external onlyRole(ADMIN_ROLE) {
        _revokeRole(role, account);
        if (role == VOTER_ROLE) {
            votingPower[account] = 0;
        }
        emit RoleRevokedFromAccount(role, account);
    }

    function delegateVotingPower(address delegatee, uint256 amount) external {
        require(hasRole(VOTER_ROLE, msg.sender), "Not a voter");
        require(votingPower[msg.sender] >= amount, "Insufficient voting power");

        votingPower[msg.sender] -= amount;
        votingPowerDelegation[msg.sender][delegatee] = amount;
        votingPower[delegatee] += amount;

        emit VotingPowerDelegated(msg.sender, delegatee, amount);
    }

    function revokeDelegation(address delegatee) external {
        uint256 delegatedAmount = votingPowerDelegation[msg.sender][delegatee];
        require(delegatedAmount > 0, "No delegation found");

        votingPowerDelegation[msg.sender][delegatee] = 0;
        votingPower[delegatee] -= delegatedAmount;
        votingPower[msg.sender] += delegatedAmount;

        emit VotingPowerRevoked(msg.sender, delegatee);
    }

    function getVotingPower(address account) external view returns (uint256) {
        return votingPower[account];
    }

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(DEFAULT_ADMIN_ROLE) {}
}
