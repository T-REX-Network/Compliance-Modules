# Contributing

This repository is where the compliance modules of T-REX v5 are written, reviewed and listed. Contributions
are welcome from anyone building on T-REX, and members of the T-REX Builders program are invited to propose
the modules they need.

## From a proposal to a listed module

1. **Open a module proposal.** Use the [module proposal](https://github.com/T-REX-Network/Compliance-Modules/issues/new?template=module-proposal.yml)
   form: the rule in one sentence, who needs it, and which movements it looks at. Check the
   [list of modules](./README.md#modules) first: an existing module with another setting may already do it.
2. **Agree on the design in the issue.** The module type (`RULE`, `SPENDER`, `TRACKER`), what it stores per
   compliance, and how it behaves on a cross-chain validation are settled before code is written.
3. **Open a pull request** with the module, its tests and its row in the README.
4. **Review.** A maintainer reviews the pull request. A module is listed once it is merged; it is deployed and
   its addresses are added to [`deployments/`](./deployments) separately.

Bugs and questions go to the [issues](https://github.com/T-REX-Network/Compliance-Modules/issues). Security
vulnerabilities go to security@t-rex.network, not to a public issue.

## Writing a module

Read [docs/writing-a-module.md](./docs/writing-a-module.md) first. In short, a module:

- lives in `contracts/modules/<Name>Module.sol`, one contract per file, and inherits `AbstractModuleUpgradeable`;
- names its types in `moduleTypes()` and overrides only the functions those types cover;
- reads the positions from the compliance (`IComplianceLedger`), never rebuilds them;
- never calls another module, and never reverts on a movement kind it does not know;
- keeps its settings per compliance and per bind nonce, in an ERC-7201 namespace;
- is deployed behind a `ModuleProxy`, with an initializer and a locked implementation.

Document every external function, event and error in NatSpec, and use custom errors. A new module declares its
own errors and events. The three modules moved from T-REX use the errors of T-REX's `ErrorsLib`.

## Writing tests

- One file per module, `test/modules/<Name>Module.t.sol`, extending `TREXSuiteTest` (a full T-REX suite with
  three registered investors), or `InteropSuiteTest` for cross-chain cases.
- Test names follow T-REX: `test_<function>_Success_When<Condition>` and `test_<function>_RevertWhen_<Condition>`.
- Every external function has a passing case, every revert has a test with the exact error, every event is
  expected at least once.
- A `RULE` is tested on a transfer, a mint and a cross-chain validation. A `TRACKER` is tested on a forced
  transfer and a recovery as well.

Before opening the pull request:

```bash
forge fmt
forge build --sizes contracts
forge lint contracts scripts
forge test
npm run coverage
```

## Dependencies

Dependencies are installed by Soldeer from git tags, pinned by commit in `soldeer.lock`. T-REX is imported as
`@trex/contracts/...` and ONCHAINID as `@onchain-id/solidity/contracts/...`.

`remappings.txt` is written by hand. When a pin moves, change the version in `foundry.toml`, the path in
`remappings.txt` and the table in the README in the same pull request, and run the whole test suite.

The helpers under `test/helpers` are copies of the T-REX test fixture, adapted where ONCHAINID 3.1 differs from
the ONCHAINID commit T-REX 5.0.2 is tested with. They are updated when the T-REX pin moves.

## Commit messages

We use [Gitmoji](https://gitmoji.dev/), as T-REX does: the emoji says what kind of change it is.

```
<emoji> [scope?][:?] <message>
```

```
✨ Add a module that limits the number of holders per country
🐛 (max-balance): Count a pending validation in the room left
```

One line, informal, saying what the change does. [commitlint](https://commitlint.js.org/) enforces it through
the `commit-msg` hook; run `npm install` once to activate the hooks. Set `HUSKY=0` to skip them.

## Releasing

A GitHub release publishes the package to npm, through `.github/workflows/npm-publish.yml`:

- the release tag is the version (`1.0.0` or `v1.0.0`); the workflow writes it into `package.json` before
  publishing, so the version in the repository does not have to match;
- a release marked as pre-release goes to the `beta` dist-tag, any other to `latest`;
- the workflow authenticates to npm through trusted publishing (OIDC): no npm token is stored in the repository,
  and the package carries a provenance attestation pointing at the workflow run that built it.

Before tagging, move the changes into a new section of `CHANGELOG.md`.

## License

By contributing, you agree that your contributions are licensed under the GNU General Public License v3.0,
like the rest of the project.
