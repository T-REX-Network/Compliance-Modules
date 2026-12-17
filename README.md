# T-REX Compliance Modules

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
├── contracts/modules/   # one file per module
├── test/modules/        # one test file per module
├── test/helpers/        # the T-REX suite the tests run against
├── scripts/             # deployment scripts
├── deployments/         # deployed addresses, per network
└── docs/                # how to write a module
```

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
