// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "forge-std/Script.sol";
import "../src/modules/GovernanceModule.sol";
import "../src/libraries/DataTypes.sol";

contract VoteScript is Script {
    function run() external {
        uint256 voterPrivateKey = vm.envUint("PRIVATE_KEY");
        address governanceProxy = vm.envAddress("GOVERNANCE_PROXY");
        uint256 proposalId = vm.envUint("PROPOSAL_ID");

        GovernanceModule governance = GovernanceModule(governanceProxy);

        vm.startBroadcast(voterPrivateKey);

        governance.castVote(proposalId, DataTypes.VoteType.For);

        console.log("Voted FOR on proposal:", proposalId);

        DataTypes.Proposal memory proposal = governance.getProposal(proposalId);
        console.log("Current FOR votes:", proposal.forVotes);
        console.log("Current AGAINST votes:", proposal.againstVotes);

        vm.stopBroadcast();
    }
}
