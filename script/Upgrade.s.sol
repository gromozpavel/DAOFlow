// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "forge-std/Script.sol";
import "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import "../src/DAOFlow.sol";
import "../src/DAOFlowV2.sol";

contract UpgradeScript is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address proxyAddress = vm.envAddress("DAOFLOW_PROXY");

        vm.startBroadcast(deployerPrivateKey);

        DAOFlowV2 newImplementation = new DAOFlowV2();

        DAOFlow proxy = DAOFlow(proxyAddress);
        proxy.upgradeTo(address(newImplementation));

        DAOFlowV2(proxyAddress).initializeV2();

        vm.stopBroadcast();

        console.log("Upgraded to V2 implementation:", address(newImplementation));
        console.log("Version:", DAOFlowV2(proxyAddress).version());
    }
}
