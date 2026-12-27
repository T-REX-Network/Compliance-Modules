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

pragma solidity 0.8.30;

/// @title ICheckpointModule
/// @dev What a paying contract reads to know who owned what at a record date.
///
/// A payer keeps the compliance address and the checkpoint number it pays against. It asks for the identities it
/// is about to pay, in pages of its own choosing, and divides by the supply of the same checkpoint. The list of
/// holders is not kept on chain: it is built from the token's events.
///
/// A checkpoint is exact within its block. {positionAtTimestamp} needs no checkpoint and answers for the end of the
/// block instead, so the two can differ when tokens move later in the block of the checkpoint.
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

    /// @dev Takes a checkpoint of `_compliance`: every position as it stands now. Costs the same whatever the number of
    ///  holders. The caller needs, without execution delay, the role that the AccessManager of the compliance gives to
    ///  this function's selector with the compliance as target. Until one is set, that is the AccessManager's admin.
    /// @param _compliance compliance to take the checkpoint of
    /// @return checkpointId number of the checkpoint
    function takeCheckpoint(address _compliance) external returns (uint256 checkpointId);

    /// @dev Number of the last checkpoint taken for `_compliance`, 0 when there is none.
    /// @param _compliance compliance to look up
    function latestCheckpointOf(address _compliance) external view returns (uint256);

    /// @dev When a checkpoint was taken and the supply it captured.
    /// @param _compliance compliance the checkpoint belongs to
    /// @param _checkpointId number of the checkpoint
    /// @return takenAt timestamp of the checkpoint, in seconds
    /// @return totalSupply supply at the checkpoint; the positions at the checkpoint add up to it
    function checkpointOf(address _compliance, uint256 _checkpointId)
        external
        view
        returns (uint256 takenAt, uint256 totalSupply);

    /// @dev What one identity owned at a checkpoint, over every wallet and every chain.
    /// @param _compliance compliance the checkpoint belongs to
    /// @param _identity ONCHAINID to look up
    /// @param _checkpointId number of the checkpoint
    function positionAt(address _compliance, address _identity, uint256 _checkpointId) external view returns (uint256);

    /// @dev {positionAt} for a page of identities, answered in the order given.
    /// @param _compliance compliance the checkpoint belongs to
    /// @param _identities ONCHAINIDs to look up
    /// @param _checkpointId number of the checkpoint
    function positionsAt(address _compliance, address[] calldata _identities, uint256 _checkpointId)
        external
        view
        returns (uint256[] memory positions);

    /// @dev What one identity owned at the end of a past timestamp, over every wallet and every chain.
    /// @param _compliance compliance the token is bound to
    /// @param _identity ONCHAINID to look up
    /// @param _timestamp timestamp in seconds, from {historyStartOf} and before the current block
    function positionAtTimestamp(address _compliance, address _identity, uint256 _timestamp)
        external
        view
        returns (uint256);

    /// @dev First timestamp {positionAtTimestamp} can answer for: the first movement or checkpoint since the module was
    ///  bound. 0 when there is none yet.
    /// @param _compliance compliance to look up
    function historyStartOf(address _compliance) external view returns (uint256);

}
