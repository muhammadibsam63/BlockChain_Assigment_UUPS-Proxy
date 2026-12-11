// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

/// @title BoxV1
/// @notice First implementation of a UUPS-upgradeable storage box.
/// @dev Deployed behind an ERC1967Proxy. All state lives in the proxy's storage;
///      this contract's own storage is never used. Storage layout here is FROZEN:
///      any future version must only append new variables after `value`.
contract BoxV1 is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    /// @notice Stored numeric value. Slot position is part of the upgrade contract.
    uint256 public value;

    /// @dev Locks the implementation contract so nobody can initialize it directly.
    ///      Without this, an attacker could initialize the bare implementation and
    ///      become its owner, which matters if the implementation ever gets
    ///      delegatecalled into a selfdestruct or otherwise misused.
    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /// @notice Sets up the proxy's owner. Replaces a constructor for proxied contracts.
    /// @dev `initializer` ensures this runs exactly once per proxy.
    /// @param initialOwner The address that will own the box and may upgrade it.
    function initialize(address initialOwner) public initializer {
        __Ownable_init(initialOwner);
        __UUPSUpgradeable_init();
    }

    /// @notice Overwrites the stored value.
    /// @param newValue The new value to store.
    function setValue(uint256 newValue) external {
        value = newValue;
    }

    /// @notice Increments the stored value by one.
    function increment() external {
        value += 1;
    }

    /// @notice Returns the implementation version.
    /// @return The version number (1 for BoxV1).
    function version() public pure virtual returns (uint256) {
        return 1;
    }

    /// @dev Authorizes an upgrade. Only the owner may upgrade.
    ///      OpenZeppelin's UUPSUpgradeable checks the new implementation's
    ///      UUPS compatibility (proxiableUUID) before this hook's effects apply.
    /// @param newImplementation The candidate implementation address.
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
}
