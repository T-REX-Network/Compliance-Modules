# Checkpoints

`CheckpointModule` gives what a payer needs, over every wallet and every chain, in two ways:

| | At a checkpoint | At a past timestamp |
|---|---|---|
| What did an identity own? | `positionAt`, `positionsAt` | `positionAtTimestamp`, `positionsAtTimestamp` |
| What was the supply? | `checkpointOf` | `totalSupplyAtTimestamp` |
| Exact at | the moment `takeCheckpoint` ran | the end of that block |
| Who acts at the record date? | a holder of the role below | nobody |

To pay pro rata, read the positions and the supply from the same column. Never mix them: tokens minted in the block of a
checkpoint, after it, are in the positions of the timestamp and not in the supply of the checkpoint.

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
