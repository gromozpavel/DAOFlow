// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "forge-std/Script.sol";
import "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import "../src/DAOFlow.sol";
import "../src/modules/RolesModule.sol";
import "../src/modules/GovernanceModule.sol";
import "../src/modules/TreasuryModule.sol";
import "../src/modules/RegistryModule.sol";

contract DeployScript is Script {
    address public constant BASE_SEPOLIA_USDC = 0x036CbD53842c5426634e7929541eC2318f3dCF7e;
    address public constant BASE_MAINNET_USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        address usdcAddress;
        if (block.chainid == 84532) {
            usdcAddress = BASE_SEPOLIA_USDC;
        } else if (block.chainid == 8453) {
            usdcAddress = BASE_MAINNET_USDC;
        } else {
            revert("Unsupported chain");
        }

        vm.startBroadcast(deployerPrivateKey);

        RolesModule rolesImpl = new RolesModule();
        ERC1967Proxy rolesProxy = new ERC1967Proxy(
            address(rolesImpl),
            abi.encodeCall(RolesModule.initialize, (deployer))
        );
        RolesModule roles = RolesModule(address(rolesProxy));

        GovernanceModule govImpl = new GovernanceModule();
        ERC1967Proxy govProxy = new ERC1967Proxy(
            address(govImpl),
            abi.encodeCall(
                GovernanceModule.initialize,
                (
                    address(roles),
                    7200,
                    50400,
                    86400,
                    100000e18,
                    40
                )
            )
        );
        GovernanceModule governance = GovernanceModule(address(govProxy));

        TreasuryModule treasuryImpl = new TreasuryModule();
        ERC1967Proxy treasuryProxy = new ERC1967Proxy(
            address(treasuryImpl),
            abi.encodeCall(
                TreasuryModule.initialize,
                (
                    address(roles),
                    usdcAddress,
                    1000000e6,
                    5000000e6
                )
            )
        );
        TreasuryModule treasury = TreasuryModule(address(treasuryProxy));

        RegistryModule registryImpl = new RegistryModule();
        ERC1967Proxy registryProxy = new ERC1967Proxy(
            address(registryImpl),
            abi.encodeCall(RegistryModule.initialize, (address(roles)))
        );
        RegistryModule registry = RegistryModule(address(registryProxy));

        DAOFlow daoFlowImpl = new DAOFlow();
        ERC1967Proxy daoFlowProxy = new ERC1967Proxy(
            address(daoFlowImpl),
            abi.encodeCall(
                DAOFlow.initialize,
                (
                    "DAOFlow",
                    address(roles),
                    address(governance),
                    address(treasury),
                    address(registry)
                )
            )
        );

        vm.stopBroadcast();

        console.log("Deployed DAOFlow Proxy:", address(daoFlowProxy));
        console.log("Deployed RolesModule Proxy:", address(rolesProxy));
        console.log("Deployed GovernanceModule Proxy:", address(govProxy));
        console.log("Deployed TreasuryModule Proxy:", address(treasuryProxy));
        console.log("Deployed RegistryModule Proxy:", address(registryProxy));
    }
}
