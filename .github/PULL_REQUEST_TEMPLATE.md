## What this changes

<!-- One or two sentences. Link the module proposal if there is one. -->

## Checklist

- [ ] `forge fmt --check`, `forge build --sizes contracts`, `forge lint contracts scripts` and `forge test` pass
- [ ] Every new external function, revert and event has a test
- [ ] NatSpec on every external function, event and error

For a new module:

- [ ] It follows [docs/writing-a-module.md](../docs/writing-a-module.md): no call to another module, no revert on an unknown movement kind
- [ ] Settings are kept per compliance and per bind nonce
- [ ] It is tested on a cross-chain validation
- [ ] Its row is added to the README
