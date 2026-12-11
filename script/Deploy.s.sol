// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {BoxV1} from "../src/BoxV1.sol";

/// @title Deploy
/// @notice Deploys BoxV1 implementation, an ERC1967Proxy in front of it, and
///         initializes the proxy in the same transaction as the proxy deployment.
/// @dev Run with:
///      forge script script/Deploy.s.sol --rpc-url $RPC_URL --broadcast
///      Requires PRIVATE_KEY in the environment. The owner is the deployer.
contract Deploy is Script {
    function run() external returns (address proxy, address implementation) {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address owner = vm.addr(deployerKey);

        vm.startBroadcast(deployerKey);

        // 1. Implementation: holds logic, its own constructor disables initializers.
        BoxV1 impl = new BoxV1();

        // 2. Proxy: stores state. Constructor runs `initialize` via delegatecall,
        //    so the initializer writes into the PROXY's storage, not impl's.
        bytes memory initData = abi.encodeCall(BoxV1.initialize, (owner));
        ERC1967Proxy proxyContract = new ERC1967Proxy(address(impl), initData);

        vm.stopBroadcast();

        proxy = address(proxyContract);
        implementation = address(impl);

        console.log("BoxV1 implementation:", implementation);
        console.log("ERC1967 proxy (use this address):", proxy);
        console.log("Owner:", owner);

        // 3. Interact through the proxy, not the implementation.
        BoxV1 box = BoxV1(proxy);
        console.log("Initial value:", box.value());
        console.log("Version:", box.version());
    }
}
