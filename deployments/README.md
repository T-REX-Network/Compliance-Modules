# Deployed addresses

One JSON file per network. A module is deployed once per network, behind a `ModuleProxy`, and serves every
compliance that binds it: its settings are kept per compliance.

```json
{
  "network": "ethereum",
  "chainId": 1,
  "modules": {
    "MaxBalancePerIdentityModule": {
      "proxy": "0x...",
      "implementation": "0x...",
      "release": "1.0.0"
    }
  }
}
```

| Field | Meaning |
|---|---|
| `proxy` | The address to bind with `addModule` or `addAndSetModule`. It does not change when the module is upgraded. |
| `implementation` | The code behind the proxy today. |
| `release` | The tag of this repository the implementation was built from. |

An address is added in the pull request that follows the deployment, with a link to the deployment transaction
in its description. CI checks that every file parses and that every address is well formed; it does not read
the chain.
