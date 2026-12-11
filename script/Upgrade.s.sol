// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {BoxV1} from "../src/BoxV1.sol";
import {BoxV2} from "../src/BoxV2.sol";

/// @title Upgrade
/// @notice Deploys BoxV2 and upgrades an existing proxy to it.
/// @dev Run with:
///      PROXY_ADDRESS=0x... forge script script/Upgrade.s.sol --rpc-url $RPC_URL --broadcast
///      The signer (PRIVATE_KEY) must be the proxy's current owner, or the call reverts.
contract Upgrade is Script {
    function run() external {
        uint256 ownerKey = vm.envUint("PRIVATE_KEY");
        address proxy = vm.envAddress("PROXY_ADDRESS");

        BoxV1 boxV1 = BoxV1(proxy);
        uint256 valueBefore = boxV1.value();
        console.log("Value before upgrade:", valueBefore);
        console.log("Version before upgrade:", boxV1.version());

        vm.startBroadcast(ownerKey);

        BoxV2 newImpl = new BoxV2();
        // upgradeToAndCall(newImpl, "") performs the upgrade with no follow-up call.
        // OZ v5 names this function upgradeToAndCall; upgradeTo was removed.
        BoxV1(proxy).upgradeToAndCall(address(newImpl), "");

        vm.stopBroadcast();

        BoxV2 upgraded = BoxV2(proxy);
        console.log("New implementation:", address(newImpl));
        console.log("Version after upgrade:", upgraded.version());
        console.log("Value after upgrade (should match before):", upgraded.value());
        require(upgraded.value() == valueBefore, "storage value changed during upgrade");
    }
}
