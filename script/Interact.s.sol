// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "forge-std/Script.sol";
import "../src/DAOFlow.sol";
import "../src/modules/GovernanceModule.sol";
import "../src/modules/TreasuryModule.sol";
import "../src/libraries/DataTypes.sol";

contract InteractScript is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");

        address daoFlowProxy = vm.envAddress("DAOFLOW_PROXY");
        address governanceProxy = vm.envAddress("GOVERNANCE_PROXY");

        DAOFlow daoFlow = DAOFlow(daoFlowProxy);
        GovernanceModule governance = GovernanceModule(governanceProxy);

        vm.startBroadcast(deployerPrivateKey);

        bytes memory proposalData = abi.encode(
            0x742d35Cc6634C0532925a3b844Bc9e7595f0bEb1,
            50000e6,
            "Community contributor payment"
        );

        uint256 proposalId = governance.createProposal(
            DataTypes.ProposalType.Treasury,
            proposalData,
            "Proposal: Pay contributor for Q4 2025 work"
        );

        console.log("Created proposal:", proposalId);
        console.log("Voting starts at block:", governance.getProposal(proposalId).startBlock);

        vm.stopBroadcast();
    }
}
