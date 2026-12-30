# T-REX Compliance Modules

![GitHub](https://img.shields.io/github/license/T-REX-Network/Compliance-Modules?color=green)
![GitHub release (latest by date)](https://img.shields.io/github/v/release/T-REX-Network/Compliance-Modules)
![npm](https://img.shields.io/npm/v/@t-rex-network/compliance-modules)
![GitHub Workflow Status (branch)](https://img.shields.io/github/actions/workflow/status/T-REX-Network/Compliance-Modules/test.yml?branch=main)
![GitHub Release Date](https://img.shields.io/github/release-date/T-REX-Network/Compliance-Modules)

---

<br><br>

<p align="center">
  <img src="./docs/img/T-REX.png" width="150" title="t-rex">
</p>

## Overview

The compliance modules of [T-REX](https://github.com/T-REX-Network/T-REX) v5, in one place.

A compliance module is a rule about who may hold or move an [ERC-3643](https://eips.ethereum.org/EIPS/eip-3643)
token: a cap per investor, an allowlist of operators, a limit per country. The issuer binds the modules it needs
to the token's `ModularCompliance`, and the compliance asks each of them before and after every movement.

This repository holds the modules themselves, their tests, and the addresses at which they are deployed. The
compliance, the module interface (`IModule`) and the base contract every module inherits
(`AbstractModuleUpgradeable`) stay in T-REX and are imported from there.

## Modules

| Module | Type | What it does |
|---|---|---|
| [`MaxBalancePerIdentityModule`](./contracts/modules/MaxBalancePerIdentityModule.sol) | `RULE` | Caps what one identity may own, over every wallet and every chain. |
| [`SpenderVerificationModule`](./contracts/modules/SpenderVerificationModule.sol) | `SPENDER` | Requires the spender of a `transferFrom`, or the spender named on a cross-chain validation, to be a wallet the token's registry admits. |
| [`SpenderWhitelistModule`](./contracts/modules/SpenderWhitelistModule.sol) | `SPENDER` | Restricts `transferFrom`, and the spender a validation may name, to an allowlist of operators chosen by the issuer. |
| [`SupplyLimitModule`](./contracts/modules/SupplyLimitModule.sol) | `RULE` | Caps how many tokens may exist at once, every chain included. A burn gives its room back. |
| [`HolderLimitModule`](./contracts/modules/HolderLimitModule.sol) | `RULE`, `TRACKER` | Caps how many identities may own the token at once. Binds only while the token has no supply. |
| [`LockupModule`](./contracts/modules/LockupModule.sol) | `RULE` | Keeps an amount of an identity's tokens from being sold before a release date. |
| [`MaxSentPerWindowModule`](./contracts/modules/MaxSentPerWindowModule.sol) | `RULE`, `TRACKER` | Caps what one identity may send to others within a window of time. |
| [`IdentityBlocklistModule`](./contracts/modules/IdentityBlocklistModule.sol) | `RULE`, `TRACKER` | Refuses transfers, mints and moves from this chain to a satellite that involve an identity the issuer has blocked, on every wallet it has. |
| [`CheckpointModule`](./contracts/modules/CheckpointModule.sol) | `TRACKER` | Remembers what every identity owned at a record date, for a dividend or a coupon paid later, and what it owned at a past timestamp. Taking a checkpoint has its own role, see [the docs](./docs/checkpoints.md). Read through [`ICheckpointModule`](./contracts/interfaces/ICheckpointModule.sol). |

The three types (`RULE`, `SPENDER`, `TRACKER`) and everything else needed to write a module are explained in
[docs/writing-a-module.md](./docs/writing-a-module.md).

## Deployed addresses

The addresses of the modules on each network are kept in [`deployments/`](./deployments), one file per network.
A module is deployed once per network, behind a proxy, and shared by every token: bind the proxy address.

| Network | Chain id | File |
|---|---|---|
| Ethereum | 1 | [`deployments/ethereum.json`](./deployments/ethereum.json) |
| Base Sepolia (testing) | 84532 | [`deployments/base-sepolia.json`](./deployments/base-sepolia.json) |

No module is listed yet. See [deployments/README.md](./deployments/README.md) for the format.

## Versions

| Dependency | Version |
|---|---|
| [T-REX](https://github.com/T-REX-Network/T-REX) | `5.0.2` |
| [ONCHAINID](https://github.com/T-REX-Network/ONCHAINID) | `3.1.0-beta2` |
| OpenZeppelin Contracts and Contracts Upgradeable | `5.7.0` |
| Solidity | `0.8.30`, EVM `cancun`, optimizer at 200 runs |

The compiler settings are those of T-REX 5.0.2. The pins move with the T-REX and ONCHAINID releases.

## Getting started

```bash
git clone https://github.com/T-REX-Network/Compliance-Modules.git
cd Compliance-Modules
forge soldeer install   # dependencies, pinned in soldeer.lock
forge build
forge test
```

[Foundry](https://getfoundry.sh/) is the only requirement. `npm install` is optional: it installs the commit
hooks (commit message check, `forge fmt --check`).

```
├── contracts/modules/     # one file per module
├── contracts/interfaces/  # what other contracts import to call a module
├── test/modules/          # one test file per module
├── test/helpers/          # the T-REX suite the tests run against
├── scripts/               # deployment scripts
├── deployments/           # deployed addresses, per network
├── docs/                  # how to write a module
└── CHANGELOG.md
```

## Using the package

```bash
npm install @t-rex-network/compliance-modules
```

The package holds the sources under `contracts/modules/` and `contracts/interfaces/`, and the Foundry artifacts,
ABI and bytecode, under `out/<Module>.sol/<Module>.json`. To compile against the sources, install the T-REX,
ONCHAINID and OpenZeppelin packages next to it and map the import prefixes the sources use:

```bash
npm install @t-rex-network/t-rex@5.0.2 @t-rex-network/onchainid@3.1.0-beta2 \
  @openzeppelin/contracts@5.7.0 @openzeppelin/contracts-upgradeable@5.7.0
```

```
@t-rex-network/compliance-modules/=node_modules/@t-rex-network/compliance-modules/
@trex/=node_modules/@t-rex-network/t-rex/
@onchain-id/solidity/=node_modules/@t-rex-network/onchainid/
@openzeppelin/contracts/=node_modules/@openzeppelin/contracts/
@openzeppelin/contracts-upgradeable/=node_modules/@openzeppelin/contracts-upgradeable/
```

A release marked as pre-release on GitHub is published under the `beta` dist-tag, any other under `latest`.

## Proposing a module

If you are building on T-REX and a rule you need is missing, propose it. Members of the T-REX Builders program
are invited to open a [module proposal](https://github.com/T-REX-Network/Compliance-Modules/issues/new?template=module-proposal.yml)
and to contribute the module itself. [CONTRIBUTING.md](./CONTRIBUTING.md) describes the path from a proposal to
a listed module.

## Security

Please report security vulnerabilities to security@t-rex.network rather than opening a public issue.

## License

Copyright (C) 2026 Digital Asset Operational Services ISAC Ltd. ("T-REX Network").

This project is licensed under the GNU General Public License v3.0. See [LICENSE.md](./LICENSE.md) for the full
license text and [NOTICE.md](./NOTICE.md) for copyright and trademark information.
