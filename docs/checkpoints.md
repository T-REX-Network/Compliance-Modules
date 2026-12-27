# Checkpoints

`CheckpointModule` answers two questions about an identity, over every wallet and every chain:

| Question | Function | Exact at |
|---|---|---|
| What did it own at a checkpoint? | `positionAt`, `positionsAt` | the moment `takeCheckpoint` ran |
| What did it own at a past timestamp? | `positionAtTimestamp` | the end of that block |

Use a checkpoint to pay: it also keeps the supply to divide by. Use a timestamp to look back without planning ahead.

## Who may take a checkpoint

`takeCheckpoint(compliance)` is called on the module by a holder of a role that you choose. The role is set in the
AccessManager of the token, with the **compliance** as target, not the module: the module is shared by every token.

```solidity
bytes4[] memory selectors = new bytes4[](1);
selectors[0] = ICheckpointModule.takeCheckpoint.selector;

uint64 checkpointRole = RolesLib.forDomain(domainId, "CHECKPOINT_TAKER");
accessManager.setTargetFunctionRole(address(compliance), selectors, checkpointRole);
accessManager.grantRole(checkpointRole, payingContract, 0);
```

Until this is done, only the admin of the AccessManager can take one. The owner of the compliance needs the role like
anyone else. A role granted with an execution delay is refused.

## From when a timestamp can be read

The history starts at the first movement or checkpoint after the module is bound, see `historyStartOf`. An earlier
timestamp reverts, and so does the current one, which is not over yet. Removing the module closes the history: what was
recorded before cannot be read again, even once it is bound again.

To start the history of a token that already circulates, take a checkpoint right after binding the module.
