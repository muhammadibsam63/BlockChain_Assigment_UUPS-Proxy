# UUPS Upgradeable Proxy (Foundry)

A smart-contract-only demonstration of the UUPS (EIP-1822) upgrade pattern with
ERC-1967 storage slots, built with Solidity 0.8.24, Foundry, and OpenZeppelin
Contracts Upgradeable v5.1.0.

> **Not audited.** This is an educational project. It has not been independently
> audited. Do not deploy it to mainnet or use it to hold real value without a
> professional audit.

## Versions

| Dependency | Pinned version |
|---|---|
| forge-std | v1.9.4 |
| openzeppelin-contracts | v5.1.0 |
| openzeppelin-contracts-upgradeable | v5.1.0 |
| Solidity | 0.8.24 (pragma `^0.8.20`) |
| Foundry (forge) | 1.5.1-stable |

## Verified status

Verified in the build environment (Foundry 1.5.1-stable, solc 0.8.24, Anvil):

- `forge build`: compiles successfully.
- `forge test`: 19 of 19 tests pass.
- Deploy script: runs on Anvil, proxy at the printed address is initialized to owner = deployer, version 1.
- Upgrade script: runs on Anvil, version goes 1 → 2, `value` is unchanged (124 before and after), and the V2 `setMessage` works.

Sepolia deployment has **not** been performed or verified.

## Concepts

### 1. What is a proxy contract?
A proxy is a small contract that holds **state** and forwards every call to a
separate **implementation** contract that holds **logic**. Users always talk to
the proxy address, so that address never changes even when the logic is replaced.

### 2. What is UUPS?
UUPS (Universal Upgradeable Proxy Standard, EIP-1822) places the upgrade logic
in the **implementation**, not the proxy. The proxy stays minimal. The
implementation exposes `upgradeToAndCall`, which writes the new implementation
address into the proxy's ERC-1967 slot. OpenZeppelin's `UUPSUpgradeable` provides this.

### 3. How delegatecall works in UUPS
When a user calls the proxy, the proxy executes `delegatecall` into the
implementation. The implementation's code runs, but it reads and writes the
**proxy's storage**. So the state lives in the proxy and the code lives in the
implementation. `msg.sender` and `msg.value` are preserved across the call.

### 4. Proxy vs implementation
| | Proxy (`ERC1967Proxy`) | Implementation (`BoxV1` / `BoxV2`) |
|---|---|---|
| Address | Fixed, shared by users | Changes on each upgrade |
| Holds | Storage (all state) | Code only |
| Changes | Never replaced | Replaced via `upgradeToAndCall` |

### 5. ERC-1967 storage slots
The implementation address is stored at a fixed pseudo-random slot to avoid
colliding with the implementation's own variables:

- Implementation slot: `keccak256("eip1967.proxy.implementation") - 1`
- Admin slot: `keccak256("eip1967.proxy.admin") - 1`

Because these slots are far from normal sequential variables, the proxy can
store its pointer without clobbering the implementation's state.

### 6. EIP-1822 overview
EIP-1822 (Universal Upgradeable Proxy Standard) defines `proxiableUUID()`, a
function the implementation returns so the proxy can confirm the new contract
is UUPS-compatible and uses the correct storage slot. OpenZeppelin checks this
before accepting an upgrade. Plain contracts lacking it are rejected.

### 7. Why initializers replace constructors
A constructor runs once, at deployment, inside the implementation's own storage.
A proxy's storage is separate, so the constructor never sets up proxy state.
Instead, an `initialize()` function runs through the proxy via `delegatecall`,
and the `initializer` modifier ensures it runs only once.

### 8. What `_disableInitializers()` does
The implementation contract is itself deployed as a standalone contract. Without
protection, anyone could call `initialize()` on that bare implementation and
become its owner. `_disableInitializers()` in the constructor marks it as
already initialized, so direct calls revert. Only the proxy's storage can be initialized.

### 9. How `_authorizeUpgrade()` protects upgrades
`upgradeToAndCall` calls the internal hook `_authorizeUpgrade`. BoxV1 applies
`onlyOwner` there, so only the owner can switch implementations. Without this
check, anyone could point the proxy at malicious code.

### 10. Storage layout compatibility
Storage is addressed by slot, and variables are assigned slots in declaration
order. An upgrade is safe only if:
- existing variables keep their **order and types**;
- new variables are **appended** after existing ones;
- no variable is removed or renamed in a way that shifts later slots.

`BoxV2` inherits `BoxV1` and appends `message` after `value`, so `value` keeps its slot.
OpenZeppelin's own upgradeable state uses ERC-7201 namespaced slots, which
avoids sequential collisions with new variables.

**Caveat:** `BoxV1` has no storage gap. Real projects often reserve gap slots
in base contracts so future base-contract variables don't collide. This demo
does not, and that is a known limitation.

### 11. BoxV1 deployment
`script/Deploy.s.sol`:
1. Deploys `BoxV1` (implementation).
2. Deploys `ERC1967Proxy(impl, initData)`. The `initData` is `initialize(owner)`,
   so initialization happens in the same transaction. This is the **safe** pattern.
3. Prints the proxy address. Use this address from now on.

### 12. BoxV1 to BoxV2 upgrade
`script/Upgrade.s.sol`:
1. Reads the current value and version.
2. Deploys `BoxV2`.
3. Calls `upgradeToAndCall(newImpl, "")` as the owner.
4. Verifies version = 2 and value unchanged.

### 13. How to verify state preservation
After upgrading, `value()` should equal the value before the upgrade, `owner()`
should be unchanged, and `version()` should be 2. The upgrade script asserts the
value check with `require`.

### 14. Security risks and best practices
- **Uninitialized proxy:** a proxy deployed without init data can be claimed by
  the first caller of `initialize()`. Always initialize atomically in the proxy
  constructor (as `Deploy.s.sol` does).
- **Implementation takeover:** protected by `_disableInitializers()`.
- **Unauthorized upgrade:** protected by `onlyOwner` in `_authorizeUpgrade`.
- **Storage collision:** never reorder, remove, or change the type of existing
  variables. Append only. Consider storage gaps in base contracts.
- **Invalid implementation:** OpenZeppelin rejects addresses lacking `proxiableUUID`.
- **Owner key compromise:** the owner can replace all logic. Use a multisig or
  timelock in production.
- **Not audited.**

### 15. UUPS vs Transparent Proxy
| | UUPS | Transparent |
|---|---|---|
| Upgrade logic | In the implementation | In the proxy |
| Proxy size | Smaller, cheaper to deploy | Larger |
| Forget the upgrade function in V2 | Upgrades permanently lost | Not possible |
| Admin/user routing | None | Admin calls routed separately |

UUPS is cheaper per call, but the implementation must always include a correct
upgrade function, or it can no longer be upgraded.

## Architecture

```
User → ERC1967Proxy → BoxV1 / BoxV2 Implementation
       (fixed address)  (delegatecall, logic swappable)
```

The proxy address stays the same while its implementation can change.

## Setup

```bash
# Foundry install: https://book.getfoundry.sh/getting-started/installation
forge install --no-git foundry-rs/forge-std@v1.9.4 \
  OpenZeppelin/openzeppelin-contracts@v5.1.0 \
  OpenZeppelin/openzeppelin-contracts-upgradeable@v5.1.0
forge build
forge test -vvv
```

## Local deployment (Anvil)

```bash
anvil                                   # terminal 1
export PRIVATE_KEY=<anvil test key>     # terminal 2; never use a real key here
forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
export PROXY_ADDRESS=<proxy from output>
forge script script/Upgrade.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
```

## Sepolia deployment

Order matters: **deploy first, then upgrade.** Never upgrade before the proxy exists.

```bash
cp .env.example .env   # fill in SEPOLIA_RPC_URL, PRIVATE_KEY, ETHERSCAN_API_KEY
source .env
forge script script/Deploy.s.sol --rpc-url sepolia --broadcast --verify
export PROXY_ADDRESS=<proxy from output>
forge script script/Upgrade.s.sol --rpc-url sepolia --broadcast --verify
```

Sepolia has not been run in this build. Treat these commands as untested until you run them.

## Project structure

```
src/BoxV1.sol          first implementation
src/BoxV2.sol          upgraded implementation (inherits BoxV1)
script/Deploy.s.sol    deploy BoxV1 + proxy + initialize
script/Upgrade.s.sol   deploy BoxV2 + upgradeToAndCall
test/UUPSProxyTest.t.sol   19 tests
```

## Notes on the build environment

The standard `foundryup` installer and `binaries.soliditylang.org` were not
reachable in the build sandbox. Foundry and solc 0.8.24 were downloaded from
GitHub release assets instead. If your environment works with the standard
installer, use `solc_version` from `foundry.toml` and omit `--use`.
