# Checkpoints

`CheckpointModule` remembers what an identity owned at a checkpoint, over every wallet and every chain. A checkpoint
is exact at the moment `takeCheckpoint` ran, and keeps the supply to divide by.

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
