// SPDX-License-Identifier: GPL-3.0
//
//                                             :+#####%%%%%%%%%%%%%%+
//                                         .-*@@@%+.:+%@@@@@%%#***%@@%=
//                                     :=*%@@@#=.      :#@@%       *@@@%=
//                       .-+*%@%*-.:+%@@@@@@+.     -*+:  .=#.       :%@@@%-
//                   :=*@@@@%%@@@@@@@@@%@@@-   .=#@@@%@%=             =@@@@#.
//             -=+#%@@%#*=:.  :%@@@@%.   -*@@#*@@@@@@@#=:-              *@@@@+
//            =@@%=:.     :=:   *@@@@@%#-   =%*%@@@@#+-.        =+       :%@@@%-
//           -@@%.     .+@@@     =+=-.         @@#-           +@@@%-       =@@@@%:
//          :@@@.    .+@@#%:                   :    .=*=-::.-%@@@+*@@=       +@@@@#.
//          %@@:    +@%%*                         =%@@@@@@@@@@@#.  .*@%-       +@@@@*.
//         #@@=                                .+@@@@%:=*@@@@@-      :%@%:      .*@@@@+
//        *@@*                                +@@@#-@@%-:%@@*          +@@#.      :%@@@@-
//       -@@%           .:-=++*##%%%@@@@@@@@@@@@*. :@+.@@@%:            .#@@+       =@@@@#:
//      .@@@*-+*#%%%@@@@@@@@@@@@@@@@%%#**@@%@@@.   *@=*@@#                :#@%=      .#@@@@#-
//      -%@@@@@@@@@@@@@@@*+==-:-@@@=    *@# .#@*-=*@@@@%=                 -%@@@*       =@@@@@%-
//         -+%@@@#.   %@%%=   -@@:+@: -@@*    *@@*-::                   -%@@%=.         .*@@@@@#
//            *@@@*  +@* *@@##@@-  #@*@@+    -@@=          .         :+@@@#:           .-+@@@%+-
//             +@@@%*@@:..=@@@@*   .@@@*   .#@#.       .=+-       .=%@@@*.         :+#@@@@*=:
//              =@@@@%@@@@@@@@@@@@@@@@@@@@@@%-      :+#*.       :*@@@%=.       .=#@@@@%+:
//               .%@@=                 .....    .=#@@+.       .#@@@*:       -*%@@@@%+.
//                 +@@#+===---:::...         .=%@@*-         +@@@+.      -*@@@@@%+.
//                  -@@@@@@@@@@@@@@@@@@@@@@%@@@@=          -@@@+      -#@@@@@#=.
//                    ..:::---===+++***###%%%@@@#-       .#@@+     -*@@@@@#=.
//                                           @@@@@@+.   +@@*.   .+@@@@@%=.
//                                          -@@@@@=   =@@%:   -#@@@@%+.
//                                          +@@@@@. =@@@=  .+@@@@@*:
//                                          #@@@@#:%@@#. :*@@@@#-
//                                          @@@@@%@@@= :#@@@@+.
//                                         :@@@@@@@#.:#@@@%-
//                                         +@@@@@@-.*@@@*:
//                                         #@@@@#.=@@@+.
//                                         @@@@+-%@%=
//                                        :@@@#%@%=
//                                        +@@@@%-
//                                        :#%%=
//

// T-REX Smart Contracts
// The ERC-3643 token suite of the T-REX ecosystem.
//
// Copyright (C) 2026 Digital Asset Operational Services ISAC Ltd. ("T-REX Network")
//
// This file is part of the T-REX smart contract suite.
//
// This program is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with this program. If not, see <https://www.gnu.org/licenses/>.

pragma solidity ^0.8.27;

/// @title ICheckpointModule
/// @dev What a paying contract reads to know who owned what at a record date.
///
/// A payer keeps the compliance address and either a checkpoint number or a timestamp. It asks for the identities it
/// is about to pay, in pages of its own choosing, and divides by the supply. The list of holders is not kept on
/// chain: it is built from the token's events.
///
/// The positions and the supply must come from the same checkpoint, or from the same timestamp, never one of each. A
/// checkpoint is exact within its block and a timestamp answers for the end of the block, so the two can differ when
/// tokens move later in the block of the checkpoint.
interface ICheckpointModule {

    /// @dev Emitted when a checkpoint is taken.
    /// @param compliance compliance whose positions the checkpoint captures
    /// @param checkpointId number of the checkpoint, starting at 1 and never reused for this compliance
    /// @param totalSupply supply of the token at the checkpoint, every chain included
    event CheckpointTaken(address indexed compliance, uint256 indexed checkpointId, uint256 totalSupply);

    /// @dev Reverts when the number was never taken, or was taken before the module was last removed.
    /// @param compliance compliance the read was for
    /// @param checkpointId number that cannot be answered
    error CheckpointModule_UnknownCheckpoint(address compliance, uint256 checkpointId);

    /// @dev Reverts when the compliance no longer reports its movements here, so the history has a gap.
    /// @param compliance compliance the read was for
    error CheckpointModule_NotTracking(address compliance);

    /// @dev Reverts when the timestamp is not over yet: a movement could still change the answer.
    /// @param timestamp timestamp asked for, in seconds
    error CheckpointModule_TimestampNotPast(uint256 timestamp);

    /// @dev Reverts when the timestamp is older than the movements the module knows.
    /// @param compliance compliance the read was for
    /// @param timestamp timestamp asked for, in seconds
    /// @param historyStart first timestamp that can be read, 0 when nothing was recorded yet
    error CheckpointModule_BeforeHistory(address compliance, uint256 timestamp, uint256 historyStart);

    /// @notice Takes a checkpoint of `_compliance`: every position as it stands now, and the supply.
    /// @dev Costs the same whatever the number of holders. The caller needs, without execution delay, the role that the
    ///  AccessManager of the compliance gives to this function's selector with the compliance as target. Until one is
    ///  set, that is the AccessManager's admin.
    /// @param _compliance compliance to take the checkpoint of
    /// @return checkpointId number of the checkpoint
    function takeCheckpoint(address _compliance) external returns (uint256 checkpointId);

    /// @notice Number of the last checkpoint taken for `_compliance`.
    /// @param _compliance compliance to look up
    /// @return number of the checkpoint, 0 when there is none
    function latestCheckpointOf(address _compliance) external view returns (uint256);

    /// @notice When a checkpoint was taken and the supply it captured.
    /// @param _compliance compliance the checkpoint belongs to
    /// @param _checkpointId number of the checkpoint
    /// @return takenAt timestamp of the checkpoint, in seconds
    /// @return totalSupply supply at the checkpoint; the positions at the checkpoint add up to it
    function checkpointOf(address _compliance, uint256 _checkpointId)
        external
        view
        returns (uint256 takenAt, uint256 totalSupply);

    /// @notice What one identity owned at a checkpoint, over every wallet and every chain.
    /// @param _compliance compliance the checkpoint belongs to
    /// @param _identity ONCHAINID to look up
    /// @param _checkpointId number of the checkpoint
    /// @return amount of tokens the identity owned
    function positionAt(address _compliance, address _identity, uint256 _checkpointId) external view returns (uint256);

    /// @notice {positionAt} for a page of identities.
    /// @param _compliance compliance the checkpoint belongs to
    /// @param _identities ONCHAINIDs to look up
    /// @param _checkpointId number of the checkpoint
    /// @return positions amount of tokens each identity owned, in the order given
    function positionsAt(address _compliance, address[] calldata _identities, uint256 _checkpointId)
        external
        view
        returns (uint256[] memory positions);

    /// @notice What one identity owned at the end of a past timestamp, over every wallet and every chain.
    /// @param _compliance compliance the token is bound to
    /// @param _identity ONCHAINID to look up
    /// @param _timestamp timestamp in seconds, from {historyStartOf} and before the current block
    /// @return amount of tokens the identity owned
    function positionAtTimestamp(address _compliance, address _identity, uint256 _timestamp)
        external
        view
        returns (uint256);

    /// @notice {positionAtTimestamp} for a page of identities.
    /// @param _compliance compliance the token is bound to
    /// @param _identities ONCHAINIDs to look up
    /// @param _timestamp timestamp in seconds, from {historyStartOf} and before the current block
    /// @return positions amount of tokens each identity owned, in the order given
    function positionsAtTimestamp(address _compliance, address[] calldata _identities, uint256 _timestamp)
        external
        view
        returns (uint256[] memory positions);

    /// @notice Supply of the token at the end of a past timestamp, every chain included.
    /// @param _compliance compliance the token is bound to
    /// @param _timestamp timestamp in seconds, from {historyStartOf} and before the current block
    /// @return supply at that timestamp; the positions at the same timestamp add up to it
    function totalSupplyAtTimestamp(address _compliance, uint256 _timestamp) external view returns (uint256);

    /// @notice First timestamp that can be read: the first movement or checkpoint since the module was bound.
    /// @param _compliance compliance to look up
    /// @return timestamp in seconds, 0 when there is none yet
    function historyStartOf(address _compliance) external view returns (uint256);

}
