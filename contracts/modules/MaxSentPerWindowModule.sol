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

import { Math } from "@openzeppelin/contracts/utils/math/Math.sol";

import { IComplianceLedger } from "@trex/contracts/compliance/modular/IComplianceLedger.sol";
import { MovementKindLib } from "@trex/contracts/compliance/modular/MovementKindLib.sol";
import { AbstractModuleUpgradeable } from "@trex/contracts/compliance/modular/modules/AbstractModuleUpgradeable.sol";
import { IModule } from "@trex/contracts/compliance/modular/modules/IModule.sol";
import { ErrorsLib } from "@trex/contracts/libraries/ErrorsLib.sol";
import {
    AccessManagedOwnableBase,
    AccessManagedOwnableUpgradeable
} from "@trex/contracts/utils/AccessManagedOwnableUpgradeable.sol";

/// @title MaxSentPerWindowModule
/// @dev Caps what one identity may send to others within a window of time, per compliance: "no more than 10,000
/// tokens in 30 days".
///
/// The window is the simple kind. It opens with the identity's first counted transfer and closes one duration later,
/// so an identity can send the limit at the end of one window and again at the start of the next.
///
/// Only what the investor does counts: a transfer, and a cross-chain movement when it settles. A mint, a burn, a
/// forced transfer, a recovery, a delegation and any kind this module was not written for are neither limited nor
/// counted. An open validation takes its room until it settles or is discarded.
contract MaxSentPerWindowModule is AbstractModuleUpgradeable, AccessManagedOwnableUpgradeable {

    /// @dev The rule of a compliance.
    struct Window {
        uint256 maxSent;
        /// In seconds.
        uint256 duration;
    }

    /// @dev What an identity sent, and since when.
    struct SentAmount {
        uint256 amount;
        /// Timestamp of the first counted transfer of the window, in seconds.
        uint256 windowOpenedAt;
    }

    /// @dev Emitted when the rule of a compliance changes.
    /// @param compliance compliance the rule belongs to
    /// @param maxSent largest amount one identity may send within a window
    /// @param duration length of a window, in seconds
    event WindowSet(address indexed compliance, uint256 maxSent, uint256 duration);

    /// @dev Reverts when a window is given no duration: it would close as it opens and limit nothing.
    error MaxSentPerWindowModule_ZeroDuration();

    /// @custom:storage-location erc7201:erc3643.storage.MaxSentPerWindowModule
    struct MaxSentStorage {
        /// The rule per compliance, scoped by the bind nonce so an unbind discards it. A limit of zero, which is also
        /// what an unset rule reads as, refuses every transfer: bind with `addAndSetModule`.
        mapping(address compliance => mapping(uint256 nonce => Window)) windows;
        /// What each identity sent in its last window.
        mapping(address compliance => mapping(uint256 nonce => mapping(address identity => SentAmount))) sentAmounts;
    }

    // keccak256(abi.encode(uint256(keccak256("erc3643.storage.MaxSentPerWindowModule")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant _MAX_SENT_STORAGE_LOCATION =
        0x9e24ffd16f514c4405c920679ce31554ce9a2f2cc3cf764239e089eab70e5900;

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

    /// @dev Sets the rule for the calling compliance. It applies at once, windows already open included. Emits
    ///  `WindowSet`.
    /// @param _maxSent largest amount one identity may send within a window
    /// @param _duration length of a window, in seconds
    function setWindow(uint256 _maxSent, uint256 _duration) external onlyComplianceCall {
        require(_duration != 0, MaxSentPerWindowModule_ZeroDuration());

        _getMaxSentStorage().windows[msg.sender][getNonce(msg.sender)] =
            Window({ maxSent: _maxSent, duration: _duration });
        emit WindowSet(msg.sender, _maxSent, _duration);
    }

    /// @inheritdoc IModule
    /// @dev Adds what was sent to the identity's window, opening a new one when the last has closed. A settlement
    ///  counts in the window it lands in.
    function afterTransfer(TransferContext calldata _context) external override onlyComplianceCall {
        if (!_isInvestorSending(_context)) return;

        uint256 alreadySent = sentInWindow(msg.sender, _context.fromIdentity);
        SentAmount storage sent =
            _getMaxSentStorage().sentAmounts[msg.sender][getNonce(msg.sender)][_context.fromIdentity];
        if (!_isWindowOpen(msg.sender, sent.windowOpenedAt)) sent.windowOpenedAt = block.timestamp;
        sent.amount = alreadySent + _context.amountMax;
    }

    /// @inheritdoc IModule
    /// @dev The room left in the sender's window, less what open validations already promise out.
    function allowedAmount(TransferContext calldata _context) external view override returns (uint256) {
        if (!_isInvestorSending(_context)) return type(uint256).max;

        (uint256 maxSent,) = windowOf(_context.compliance);
        uint256 leftInWindow = Math.saturatingSub(maxSent, sentInWindow(_context.compliance, _context.fromIdentity));
        return
            Math.saturatingSub(leftInWindow, IComplianceLedger(_context.compliance).pendingOutOf(_context.fromIdentity));
    }

    /// @inheritdoc IModule
    function moduleTypes() external pure returns (ModuleType[] memory types) {
        types = new ModuleType[](2);
        types[0] = ModuleType.RULE;
        types[1] = ModuleType.TRACKER;
    }

    /// @inheritdoc IModule
    /// @dev Binds anywhere. Counting starts at binding, with every window empty.
    function isPlugAndPlay() external pure returns (bool) {
        return true;
    }

    /// @inheritdoc IModule
    function canComplianceBind(address) external pure returns (bool) {
        return true;
    }

    /// @inheritdoc IModule
    function name() external pure returns (string memory) {
        return "MaxSentPerWindowModule";
    }

    /// @dev The rule configured for `_compliance`.
    /// @param _compliance compliance to look up
    /// @return maxSent largest amount one identity may send within a window
    /// @return duration length of a window, in seconds
    function windowOf(address _compliance) public view returns (uint256 maxSent, uint256 duration) {
        Window storage window = _getMaxSentStorage().windows[_compliance][getNonce(_compliance)];
        return (window.maxSent, window.duration);
    }

    /// @dev What an identity has sent in its open window: zero once the window has closed.
    /// @param _compliance compliance to look up
    /// @param _identity ONCHAINID to look up
    /// @return amount of tokens counted in the open window
    function sentInWindow(address _compliance, address _identity) public view returns (uint256) {
        SentAmount storage sent = _getMaxSentStorage().sentAmounts[_compliance][getNonce(_compliance)][_identity];
        return _isWindowOpen(_compliance, sent.windowOpenedAt) ? sent.amount : 0;
    }

    /// @dev See {IERC165-supportsInterface}.
    function supportsInterface(bytes4 _interfaceId)
        public
        view
        virtual
        override(AbstractModuleUpgradeable, AccessManagedOwnableBase)
        returns (bool)
    {
        return AbstractModuleUpgradeable.supportsInterface(_interfaceId)
            || AccessManagedOwnableBase.supportsInterface(_interfaceId);
    }

    /// @dev Only the configured AccessManager role may upgrade the implementation.
    function _authorizeUpgrade(address) internal override restricted { }

    /// @dev Whether a window opened at `_openedAt` is still running. Zero means none was ever opened.
    function _isWindowOpen(address _compliance, uint256 _openedAt) private view returns (bool) {
        if (_openedAt == 0) return false;

        (, uint256 duration) = windowOf(_compliance);
        uint256 elapsed = block.timestamp - _openedAt;
        return elapsed < duration;
    }

    /// @dev Whether the movement is an investor sending tokens to someone else. The rule and the count both ask this,
    ///  so what is limited is exactly what is counted.
    function _isInvestorSending(TransferContext calldata _context) private pure returns (bool) {
        bool isRelocation = _context.fromIdentity == _context.toIdentity;
        if (isRelocation) return false;

        return _context.kind == MovementKindLib.TRANSFER || _context.kind == MovementKindLib.CROSS_CHAIN;
    }

    /// @dev Resolves the ERC-7201 namespaced storage of this module.
    function _getMaxSentStorage() private pure returns (MaxSentStorage storage $) {
        assembly ("memory-safe") {
            $.slot := _MAX_SENT_STORAGE_LOCATION
        }
    }

}
