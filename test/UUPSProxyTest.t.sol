// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {BoxV1} from "../src/BoxV1.sol";
import {BoxV2} from "../src/BoxV2.sol";

/// @title UUPSProxyTest
/// @notice Covers deployment, functionality, upgrades, and security of the UUPS proxy.
contract UUPSProxyTest is Test {
    address internal owner = makeAddr("owner");
    address internal attacker = makeAddr("attacker");

    BoxV1 internal implV1;
    BoxV2 internal implV2;
    BoxV1 internal box; // proxy cast as BoxV1

    function setUp() public {
        implV1 = new BoxV1();
        ERC1967Proxy proxy = new ERC1967Proxy(address(implV1), abi.encodeCall(BoxV1.initialize, (owner)));
        box = BoxV1(address(proxy));
    }

    // ---------------- Deployment ----------------

    function test_Deploy_OwnerIsSet() public view {
        assertEq(box.owner(), owner);
    }

    function test_Deploy_InitialValueIsZero() public view {
        assertEq(box.value(), 0);
    }

    function test_Deploy_VersionIsOne() public view {
        assertEq(box.version(), 1);
    }

    // ---------------- Functionality ----------------

    function test_SetValue_UpdatesThroughProxy() public {
        box.setValue(42);
        assertEq(box.value(), 42);
    }

    function test_Increment_IncrementsThroughProxy() public {
        box.setValue(7);
        box.increment();
        assertEq(box.value(), 8);
    }

    // ---------------- Upgrade ----------------

    function test_Upgrade_ChangesVersionToTwo() public {
        implV2 = new BoxV2();
        vm.prank(owner);
        box.upgradeToAndCall(address(implV2), "");

        assertEq(BoxV2(address(box)).version(), 2);
    }

    function test_Upgrade_PreservesV1Storage() public {
        box.setValue(123);
        box.increment(); // 124

        implV2 = new BoxV2();
        vm.prank(owner);
        box.upgradeToAndCall(address(implV2), "");

        assertEq(box.value(), 124);
        assertEq(box.owner(), owner);
    }

    function test_Upgrade_V2FunctionalityWorks() public {
        implV2 = new BoxV2();
        vm.prank(owner);
        box.upgradeToAndCall(address(implV2), "");

        BoxV2 boxV2 = BoxV2(address(box));
        boxV2.setMessage("hello");
        assertEq(boxV2.message(), "hello");
    }

    function test_Upgrade_NewStorageStartsEmpty() public {
        implV2 = new BoxV2();
        vm.prank(owner);
        box.upgradeToAndCall(address(implV2), "");

        assertEq(BoxV2(address(box)).message(), "");
    }

    function test_Upgrade_V1StorageUnaffectedByV2Writes() public {
        box.setValue(99);

        implV2 = new BoxV2();
        vm.prank(owner);
        box.upgradeToAndCall(address(implV2), "");

        BoxV2 boxV2 = BoxV2(address(box));
        boxV2.setMessage("writing v2 state");
        boxV2.setValue(100);

        assertEq(boxV2.value(), 100);
        assertEq(boxV2.message(), "writing v2 state");
    }

    // ---------------- Security ----------------

    function test_Security_UnauthorizedUpgradeReverts() public {
        implV2 = new BoxV2();
        vm.prank(attacker);
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, attacker));
        box.upgradeToAndCall(address(implV2), "");
    }

    function test_Security_UninitializedProxyCanBeClaimed() public {
        // Demonstrates the uninitialized-proxy risk: a proxy deployed WITHOUT init
        // data can be claimed by whoever calls initialize() first.
        ERC1967Proxy fresh = new ERC1967Proxy(address(implV1), "");
        vm.prank(attacker);
        BoxV1(address(fresh)).initialize(attacker);
        assertEq(BoxV1(address(fresh)).owner(), attacker);
    }

    function test_Security_AtomicInitBlocksLateInitialization() public {
        // The safe pattern used in Deploy.s.sol: initialize in the proxy constructor.
        // Any later call to initialize() by an attacker must revert.
        vm.prank(attacker);
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        box.initialize(attacker);
        assertEq(box.owner(), owner);
    }

    function test_Security_InitializerCannotRunTwice() public {
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        box.initialize(attacker);
    }

    function test_Security_ImplementationCannotBeInitializedDirectly() public {
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        implV1.initialize(attacker);
    }

    function test_Security_InvalidImplementationRejected() public {
        // An address with no UUPS proxiableUUID (EOA / non-UUPS contract) must be rejected.
        vm.prank(owner);
        vm.expectRevert();
        box.upgradeToAndCall(address(0xdead), "");
    }

    function test_Security_NonContractImplementationRejected() public {
        address eoa = makeAddr("eoa");
        vm.prank(owner);
        vm.expectRevert();
        box.upgradeToAndCall(eoa, "");
    }

    function test_Security_NonUUPSContractRejected() public {
        // A plain contract without proxiableUUID must be rejected by the UUPS check.
        address plain = address(new PlainContract());
        vm.prank(owner);
        vm.expectRevert();
        box.upgradeToAndCall(plain, "");
    }

    function test_Security_StorageConsistentAfterMultipleUpgrades() public {
        box.setValue(5);

        implV2 = new BoxV2();
        vm.prank(owner);
        box.upgradeToAndCall(address(implV2), "");
        BoxV2(address(box)).setMessage("persist");

        // Upgrade again to a fresh V2 instance; state must still be intact.
        BoxV2 implV2b = new BoxV2();
        vm.prank(owner);
        box.upgradeToAndCall(address(implV2b), "");

        assertEq(box.value(), 5);
        assertEq(BoxV2(address(box)).message(), "persist");
        assertEq(box.owner(), owner);
    }
}

/// @dev Helper: a contract that is not UUPS-compatible.
contract PlainContract {
    function hello() external pure returns (uint256) {
        return 1;
    }
}
