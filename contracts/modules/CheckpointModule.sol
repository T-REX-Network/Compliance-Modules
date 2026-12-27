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

import { AuthorityUtils } from "@openzeppelin/contracts/access/manager/AuthorityUtils.sol";
import { IAccessManaged } from "@openzeppelin/contracts/access/manager/IAccessManaged.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { Checkpoints } from "@openzeppelin/contracts/utils/structs/Checkpoints.sol";

import { IComplianceLedger } from "@trex/contracts/compliance/modular/IComplianceLedger.sol";
import { IModularCompliance } from "@trex/contracts/compliance/modular/IModularCompliance.sol";
import { AbstractModuleUpgradeable } from "@trex/contracts/compliance/modular/modules/AbstractModuleUpgradeable.sol";
import { IModule } from "@trex/contracts/compliance/modular/modules/IModule.sol";
import { ErrorsLib } from "@trex/contracts/libraries/ErrorsLib.sol";
import {
    AccessManagedOwnableBase,
    AccessManagedOwnableUpgradeable
} from "@trex/contracts/utils/AccessManagedOwnableUpgradeable.sol";

import { ICheckpointModule } from "../interfaces/ICheckpointModule.sol";

/// @title CheckpointModule
/// @dev Remembers what every identity owned at a record date, so a coupon or a dividend can be paid later.
///
/// Taking a checkpoint writes one record, whatever the number of holders. The position an identity had is saved
/// on its first movement after the checkpoint; until then its position on the ledger is still the answer.
///
/// It refuses no movement. Positions are per identity: a recovery to another wallet of the investor changes
/// nothing, and tokens in flight between chains count for the sender until the validation settles.
///
/// The history starts at binding and stops at removal. A read after a removal reverts instead of answering from
/// positions this module stopped following.
///
/// {takeCheckpoint} has a role of its own, set per token in the AccessManager of its compliance, so a paying contract
/// can hold it and nothing else.
///
/// A payer trusts two more roles: the one that upgrades this module, and the owner of the compliance, who can reach
/// {afterTransfer} through `callModuleFunction` and save a position nobody had.
contract CheckpointModule is ICheckpointModule, AbstractModuleUpgradeable, AccessManagedOwnableUpgradeable {

    using Checkpoints for Checkpoints.Trace256;

    /// @dev One record date.
    struct Checkpoint {
        /// Timestamp, in seconds. Zero means the checkpoint was never taken.
        uint256 takenAt;
        /// Bind nonce it was taken under: a removal leaves a gap no later binding can fill.
        uint256 bindNonce;
        /// Supply of the token, every chain included.
        uint256 totalSupply;
    }

    /// @custom:storage-location erc7201:erc3643.storage.CheckpointModule
    struct CheckpointStorage {
        /// Number of the last checkpoint per compliance. Not scoped by the bind nonce, so a number a payer kept is
        /// never given to another checkpoint after a removal and a new binding.
        mapping(address compliance => uint256 checkpointId) latestCheckpoint;
        /// Every checkpoint taken.
        mapping(address compliance => mapping(uint256 checkpointId => Checkpoint)) checkpoints;
        /// Position each identity had at a checkpoint, saved on its first movement afterwards.
        mapping(address compliance => mapping(uint256 nonce => mapping(address identity => Checkpoints.Trace256)))
            savedPositions;
    }

    // keccak256(abi.encode(uint256(keccak256("erc3643.storage.CheckpointModule")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant _CHECKPOINT_STORAGE_LOCATION =
        0x555034508e42603792247976dbd56cffd7bbc903dcbe785e9191ef1ef9d59600;

    constructor() {
        _disableInitializers();
    }

    /// @dev Initializes the module behind its proxy.
    /// @param _accessManager authority gating the implementation upgrade
    function initialize(address _accessManager) external initializer {
        require(_accessManager != address(0), ErrorsLib.ZeroAddress());

        __AbstractModule_init();
        __AccessManaged_init(_accessManager);
    }

    /// @inheritdoc ICheckpointModule
    function takeCheckpoint(address _compliance)
        external
        onlyBoundCompliance(_compliance)
        returns (uint256 checkpointId)
    {
        _requireCheckpointRole(_compliance);
        _requireTracking(_compliance);
        uint256 totalSupply = IERC20(IModularCompliance(_compliance).getTokenBound()).totalSupply();

        CheckpointStorage storage $ = _getCheckpointStorage();
        checkpointId = $.latestCheckpoint[_compliance] + 1;
        $.latestCheckpoint[_compliance] = checkpointId;
        $.checkpoints[_compliance][checkpointId] =
            Checkpoint({ takenAt: block.timestamp, bindNonce: getNonce(_compliance), totalSupply: totalSupply });

        emit CheckpointTaken(_compliance, checkpointId, totalSupply);
    }

    /// @inheritdoc IModule
    /// @dev Saves the position each side had before the movement, if a checkpoint is waiting for it. Every kind is
    ///  recorded, an unknown one included: whatever moved the tokens changed who owns them.
    function afterTransfer(TransferContext calldata _ctx) external override onlyComplianceCall {
        bool ownershipUnchanged = _ctx.fromIdentity == _ctx.toIdentity;
        if (ownershipUnchanged) return;

        IComplianceLedger ledger = IComplianceLedger(msg.sender);
        if (_ctx.fromIdentity != address(0)) {
            uint256 positionBefore = ledger.positionOf(_ctx.fromIdentity) + _ctx.amountMax;
            _savePositionBefore(_ctx.fromIdentity, positionBefore);
        }
        if (_ctx.toIdentity != address(0)) {
            uint256 positionBefore = ledger.positionOf(_ctx.toIdentity) - _ctx.amountMax;
            _savePositionBefore(_ctx.toIdentity, positionBefore);
        }
    }

    /// @inheritdoc ICheckpointModule
    function latestCheckpointOf(address _compliance) external view returns (uint256) {
        return _getCheckpointStorage().latestCheckpoint[_compliance];
    }

    /// @inheritdoc ICheckpointModule
    function checkpointOf(address _compliance, uint256 _checkpointId)
        external
        view
        returns (uint256 takenAt, uint256 totalSupply)
    {
        _requireReadable(_compliance, _checkpointId);
        Checkpoint storage checkpoint = _getCheckpointStorage().checkpoints[_compliance][_checkpointId];
        return (checkpoint.takenAt, checkpoint.totalSupply);
    }

    /// @inheritdoc ICheckpointModule
    function positionAt(address _compliance, address _identity, uint256 _checkpointId) external view returns (uint256) {
        _requireReadable(_compliance, _checkpointId);
        return _positionAt(_compliance, _identity, _checkpointId);
    }

    /// @inheritdoc ICheckpointModule
    function positionsAt(address _compliance, address[] calldata _identities, uint256 _checkpointId)
        external
        view
        returns (uint256[] memory positions)
    {
        _requireReadable(_compliance, _checkpointId);
        positions = new uint256[](_identities.length);
        for (uint256 i = 0; i < _identities.length; i++) {
            positions[i] = _positionAt(_compliance, _identities[i], _checkpointId);
        }
    }

    /// @inheritdoc IModule
    function moduleTypes() external pure returns (ModuleType[] memory types) {
        types = new ModuleType[](1);
        types[0] = ModuleType.TRACKER;
    }

    /// @inheritdoc IModule
    /// @dev Binds anywhere, a circulating token included: the first checkpoint reads the ledger as it stands.
    function isPlugAndPlay() external pure returns (bool) {
        return true;
    }

    /// @inheritdoc IModule
    function canComplianceBind(address) external pure returns (bool) {
        return true;
    }

    /// @inheritdoc IModule
    function name() external pure returns (string memory) {
        return "CheckpointModule";
    }

    /// @dev See {IERC165-supportsInterface}.
    function supportsInterface(bytes4 _interfaceId)
        public
        view
        virtual
        override(AbstractModuleUpgradeable, AccessManagedOwnableBase)
        returns (bool)
    {
        return _interfaceId == type(ICheckpointModule).interfaceId
            || AbstractModuleUpgradeable.supportsInterface(_interfaceId)
            || AccessManagedOwnableBase.supportsInterface(_interfaceId);
    }

    /// @dev Only the configured AccessManager role may upgrade the implementation.
    function _authorizeUpgrade(address) internal override restricted { }

    /// @dev Saves what the calling compliance's `_identity` owned before this movement, once per checkpoint. A
    ///  later movement under the same checkpoint must not overwrite it.
    function _savePositionBefore(address _identity, uint256 _positionBefore) private {
        CheckpointStorage storage $ = _getCheckpointStorage();
        uint256 checkpointId = $.latestCheckpoint[msg.sender];
        Checkpoints.Trace256 storage savedPositions = $.savedPositions[msg.sender][getNonce(msg.sender)][_identity];

        (, uint256 lastSavedCheckpoint,) = savedPositions.latestCheckpoint();
        bool alreadySaved = lastSavedCheckpoint == checkpointId;
        if (alreadySaved) return;

        savedPositions.push(checkpointId, _positionBefore);
    }

    /// @dev The first position saved at or after the checkpoint is what the identity owned then. None saved means it
    ///  has not moved since, so the ledger still answers.
    function _positionAt(address _compliance, address _identity, uint256 _checkpointId) private view returns (uint256) {
        Checkpoints.Trace256 storage savedPositions =
            _getCheckpointStorage().savedPositions[_compliance][getNonce(_compliance)][_identity];

        (, uint256 lastSavedCheckpoint,) = savedPositions.latestCheckpoint();
        bool movedSinceCheckpoint = lastSavedCheckpoint >= _checkpointId;
        if (movedSinceCheckpoint) return savedPositions.lowerLookup(_checkpointId);

        return IComplianceLedger(_compliance).positionOf(_identity);
    }

    /// @dev The role is read on the compliance, not on this module: the module is shared, and a role on it would let
    ///  the payer of one token take checkpoints of every other. A caller with an execution delay is refused, as
    ///  nothing here could consume the scheduled operation.
    function _requireCheckpointRole(address _compliance) private view {
        address accessManager = IAccessManaged(_compliance).authority();
        (bool isAllowed,) = AuthorityUtils.canCallWithDelay(
            accessManager, msg.sender, _compliance, ICheckpointModule.takeCheckpoint.selector
        );
        require(isAllowed, IAccessManaged.AccessManagedUnauthorized(msg.sender));
    }

    /// @dev A forced removal never tells the module, so the compliance is asked whether it still reports here.
    function _requireTracking(address _compliance) private view {
        require(IModularCompliance(_compliance).isModuleBound(address(this)), CheckpointModule_NotTracking(_compliance));
    }

    /// @dev A checkpoint from an earlier binding is unknown: the movements since then were missed.
    function _requireReadable(address _compliance, uint256 _checkpointId) private view {
        Checkpoint storage checkpoint = _getCheckpointStorage().checkpoints[_compliance][_checkpointId];
        bool wasTaken = checkpoint.takenAt != 0;
        bool takenUnderThisBinding = checkpoint.bindNonce == getNonce(_compliance);

        require(wasTaken, CheckpointModule_UnknownCheckpoint(_compliance, _checkpointId));
        require(takenUnderThisBinding, CheckpointModule_UnknownCheckpoint(_compliance, _checkpointId));
        _requireTracking(_compliance);
    }

    /// @dev Resolves the ERC-7201 namespaced storage of this module.
    function _getCheckpointStorage() private pure returns (CheckpointStorage storage $) {
        assembly ("memory-safe") {
            $.slot := _CHECKPOINT_STORAGE_LOCATION
        }
    }

}
