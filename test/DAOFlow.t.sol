// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "forge-std/Test.sol";
import "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import "../src/DAOFlow.sol";
import "../src/DAOFlowV2.sol";
import "../src/modules/RolesModule.sol";
import "../src/modules/GovernanceModule.sol";
import "../src/modules/TreasuryModule.sol";
import "../src/modules/RegistryModule.sol";
import "../src/libraries/DataTypes.sol";
import "./mocks/MockUSDC.sol";

contract DAOFlowTest is Test {
    DAOFlow public daoFlow;
    RolesModule public roles;
    GovernanceModule public governance;
    TreasuryModule public treasury;
    RegistryModule public registry;
    MockUSDC public usdc;

    address public admin = address(1);
    address public proposer = address(2);
    address public voter1 = address(3);
    address public voter2 = address(4);
    address public executor = address(5);

    function setUp() public {
        vm.startPrank(admin);

        usdc = new MockUSDC();
        usdc.initialize();

        RolesModule rolesImpl = new RolesModule();
        ERC1967Proxy rolesProxy = new ERC1967Proxy(
            address(rolesImpl),
            abi.encodeCall(RolesModule.initialize, (admin))
        );
        roles = RolesModule(address(rolesProxy));

        GovernanceModule govImpl = new GovernanceModule();
        ERC1967Proxy govProxy = new ERC1967Proxy(
            address(govImpl),
            abi.encodeCall(
                GovernanceModule.initialize,
                (address(roles), 10, 100, 50, 100000e18, 40)
            )
        );
        governance = GovernanceModule(address(govProxy));

        TreasuryModule treasuryImpl = new TreasuryModule();
        ERC1967Proxy treasuryProxy = new ERC1967Proxy(
            address(treasuryImpl),
            abi.encodeCall(
                TreasuryModule.initialize,
                (address(roles), address(usdc), 1000000e6, 5000000e6)
            )
        );
        treasury = TreasuryModule(address(treasuryProxy));

        RegistryModule registryImpl = new RegistryModule();
        ERC1967Proxy registryProxy = new ERC1967Proxy(
            address(registryImpl),
            abi.encodeCall(RegistryModule.initialize, (address(roles)))
        );
        registry = RegistryModule(address(registryProxy));

        DAOFlow daoFlowImpl = new DAOFlow();
        ERC1967Proxy daoFlowProxy = new ERC1967Proxy(
            address(daoFlowImpl),
            abi.encodeCall(
                DAOFlow.initialize,
                ("DAOFlow", address(roles), address(governance), address(treasury), address(registry))
            )
        );
        daoFlow = DAOFlow(address(daoFlowProxy));

        roles.grantRoleWithPower(roles.PROPOSER_ROLE(), proposer, 0);
        roles.grantRoleWithPower(roles.VOTER_ROLE(), proposer, 500000e18);
        roles.grantRoleWithPower(roles.VOTER_ROLE(), voter1, 600000e18);
        roles.grantRoleWithPower(roles.VOTER_ROLE(), voter2, 400000e18);
        roles.grantRoleWithPower(roles.EXECUTOR_ROLE(), executor, 0);

        usdc.mint(address(treasury), 10000000e6);

        vm.stopPrank();
    }

    function testProposalCreationAndVoting() public {
        vm.startPrank(proposer);
        bytes memory data = abi.encode(voter1, 100000e6, "Payment for work");
        uint256 proposalId = governance.createProposal(
            DataTypes.ProposalType.Treasury,
            data,
            "Proposal to pay contributor"
        );
        vm.stopPrank();

        vm.roll(block.number + 11);

        vm.startPrank(voter1);
        governance.castVote(proposalId, DataTypes.VoteType.For);
        vm.stopPrank();

        vm.startPrank(voter2);
        governance.castVote(proposalId, DataTypes.VoteType.For);
        vm.stopPrank();

        DataTypes.Proposal memory proposal = governance.getProposal(proposalId);
        assertEq(uint256(proposal.state), uint256(DataTypes.ProposalState.Active));
        assertEq(proposal.forVotes, 1000000e18);
    }

    function testProposalExecution() public {
        vm.startPrank(proposer);
        bytes memory data = abi.encode(voter1, 100000e6, "Payment for work");
        uint256 proposalId = governance.createProposal(
            DataTypes.ProposalType.Treasury,
            data,
            "Proposal to pay contributor"
        );
        vm.stopPrank();

        vm.roll(block.number + 11);

        vm.startPrank(voter1);
        governance.castVote(proposalId, DataTypes.VoteType.For);
        vm.stopPrank();

        vm.startPrank(voter2);
        governance.castVote(proposalId, DataTypes.VoteType.For);
        vm.stopPrank();

        vm.roll(block.number + 100);

        governance.queueProposal(proposalId);

        DataTypes.Proposal memory proposal = governance.getProposal(proposalId);
        assertEq(uint256(proposal.state), uint256(DataTypes.ProposalState.Queued));

        vm.warp(proposal.eta + 1);

        vm.startPrank(executor);
        governance.executeProposal(proposalId);
        vm.stopPrank();

        proposal = governance.getProposal(proposalId);
        assertEq(uint256(proposal.state), uint256(DataTypes.ProposalState.Executed));
    }

    function testTreasuryPayout() public {
        vm.startPrank(admin);
        roles.grantRoleWithPower(roles.PROPOSER_ROLE(), admin, 500000e18);
        vm.stopPrank();

        vm.startPrank(admin);
        uint256 actionId = treasury.createTreasuryAction(voter1, 50000e6, "Payment");
        vm.stopPrank();

        uint256 balanceBefore = usdc.balanceOf(voter1);

        vm.startPrank(executor);
        treasury.executeTreasuryAction(actionId);
        vm.stopPrank();

        uint256 balanceAfter = usdc.balanceOf(voter1);
        assertEq(balanceAfter - balanceBefore, 50000e6);
    }

    function testVotingPowerDelegation() public {
        vm.startPrank(voter1);
        roles.delegateVotingPower(voter2, 100000e18);
        vm.stopPrank();

        assertEq(roles.getVotingPower(voter1), 500000e18);
        assertEq(roles.getVotingPower(voter2), 500000e18);
    }

    function testUpgradeToV2() public {
        DAOFlowV2 newImpl = new DAOFlowV2();

        vm.startPrank(admin);
        daoFlow.upgradeTo(address(newImpl));
        DAOFlowV2(address(daoFlow)).initializeV2();
        vm.stopPrank();

        assertEq(DAOFlowV2(address(daoFlow)).version(), 2);
    }

    function testReputationInV2() public {
        DAOFlowV2 newImpl = new DAOFlowV2();

        vm.startPrank(admin);
        daoFlow.upgradeTo(address(newImpl));
        DAOFlowV2(address(daoFlow)).initializeV2();
        vm.stopPrank();

        DAOFlowV2 v2 = DAOFlowV2(address(daoFlow));

        assertEq(v2.version(), 2);
        assertEq(v2.totalReputation(), 0);

        vm.startPrank(admin);
        v2.slashReputation(proposer, 0);
        vm.stopPrank();
    }
}
