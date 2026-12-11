// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {BoxV1} from "./BoxV1.sol";

/// @title BoxV2
/// @notice Second implementation. Adds a string `message` without touching V1 storage.
/// @dev Inherits BoxV1 so every V1 storage variable keeps its exact slot. The new
///      `message` variable is declared AFTER all inherited state, so it occupies a
///      fresh slot. Constructor and initializer are inherited; `_disableInitializers()`
///      still runs when this implementation is deployed.
///      Storage ordering: inherited V1 state (including OZ upgradeable state, which
///      uses ERC-7201 namespaced slots) is untouched; `message` is appended after it.
///      Only the relative order of state variables in the inheritance chain matters
///      for sequential slots, and here `message` is the last one declared.
contract BoxV2 is BoxV1 {
    /// @notice Message stored by V2. Appended after all V1 state.
    string public message;

    /// @notice Sets the message.
    /// @param newMessage The new message to store.
    function setMessage(string memory newMessage) external {
        message = newMessage;
    }

    /// @inheritdoc BoxV1
    function version() public pure override returns (uint256) {
        return 2;
    }
}
