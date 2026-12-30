# Change Log
All notable changes to this project will be documented in this file.

## [Unreleased]

### Added

- `SupplyLimitModule`: caps the outstanding supply, every chain included. It reads `totalSupply` from the token bound
  to the compliance, so it binds to a live token with nothing to set up but its cap.
- `HolderLimitModule`: caps how many identities own the token, whatever the number of wallets. It binds only while the
  token has no supply, and refuses a cross-chain validation toward an identity that has no place. A holder keeps their
  place while an open validation promises them tokens.
- `LockupModule`: locks an amount per identity until a release date, over every wallet and every chain.
- `MaxSentPerWindowModule`: caps what one identity sends to others in a fixed window that opens with its first
  transfer. A cross-chain movement counts when it settles.
- `IdentityBlocklistModule`: blocks an identity from sending, receiving and moving tokens from this chain to a satellite,
  on every wallet it has.
- `CheckpointModule` and its interface `ICheckpointModule`: record dates, and what each identity owned at each of
  them, for a contract that pays a dividend or a coupon. `takeCheckpoint` has a role of its own, set per token in the
  AccessManager of its compliance. `positionAtTimestamp`, `positionsAtTimestamp` and `totalSupplyAtTimestamp` need no
  checkpoint and read any past timestamp since the first movement the module saw.

## [1.0.0-beta1]

### Added

- **The compliance modules move out of T-REX.** `MaxBalancePerIdentityModule`, `SpenderVerificationModule` and
  `SpenderWhitelistModule` come from T-REX 5.0.2, with their tests and `scripts/DeployComplianceModules.s.sol`.
  Only their import paths change: the compliance, `IModule` and `AbstractModuleUpgradeable` are imported from the
  T-REX dependency as `@trex/contracts/...`. Creation code, runtime code and ABI are identical to the T-REX 5.0.2
  build, so a module already deployed from T-REX is the same code.
- Built against T-REX 5.0.2, ONCHAINID 3.1.0-beta2 and OpenZeppelin Contracts 5.7.0, with solc 0.8.30, EVM
  `cancun` and the optimizer at 200 runs, as T-REX 5.0.2.
- `deployments/`: the addresses of the deployed modules, one file per network. Empty in this release.
- npm package `@t-rex-network/compliance-modules`: the sources under `contracts/` and the Foundry artifacts
  (ABI and bytecode) under `out/`.

### Changed

- The T-REX test suite the tests run on (`test/helpers`) deploys ONCHAINID 3.1: IdentityFactory,
  ReputationRegistry and ERC734Validator sit behind ERC-1967 proxies, the claim issuer surface is `revokeClaim`,
  `isClaimRevoked` and `removeClaimFrom`, and the ERC-734 getters are served by the identity itself.
