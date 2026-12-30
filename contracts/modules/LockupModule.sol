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
import { AbstractModuleUpgradeable } from "@trex/contracts/compliance/modular/modules/AbstractModuleUpgradeable.sol";
import { IModule } from "@trex/contracts/compliance/modular/modules/IModule.sol";
import { ErrorsLib } from "@trex/contracts/libraries/ErrorsLib.sol";
import {
    AccessManagedOwnableBase,
    AccessManagedOwnableUpgradeable
} from "@trex/contracts/utils/AccessManagedOwnableUpgradeable.sol";

/// @title LockupModule
/// @dev Keeps an amount of an identity's tokens from being sold before a release date, per compliance: a founder's
/// lockup, a resale restriction after a private placement.
///
/// The lock follows the investor over every wallet and every chain, where freezing tokens on the token is per
/// wallet and has no end date. It ends by itself at the release date. Each identity has one lock at a time.
///
/// What is locked can still be burned, recovered or force-transferred by an agent, since no rule is asked there. The
/// lock keeps its amount when that happens, and then holds what the investor buys next: lower it with {setLockup}. A
/// cross-chain validation issued before the lock was set is not withdrawn: the satellite may execute it until it
/// expires, and its settlement is applied whenever it lands.
contract LockupModule is AbstractModuleUpgradeable, AccessManagedOwnableUpgradeable {

    /// @dev An amount kept until a date.
    struct Lockup {
        uint256 amount;
        /// Timestamp of the release, in seconds.
        uint256 releaseAt;
    }

    /// @dev Emitted when an identity's lock is set or replaced.
    /// @param compliance compliance the lock belongs to
    /// @param identity ONCHAINID whose tokens are locked
    /// @param lockedAmount amount kept until the release
    /// @param releaseAt timestamp of the release, in seconds
    event LockupSet(address indexed compliance, address indexed identity, uint256 lockedAmount, uint256 releaseAt);

    /// @dev Emitted when a lock is ended before its release date.
    /// @param compliance compliance the lock belonged to
    /// @param identity ONCHAINID that is released
    event LockupRemoved(address indexed compliance, address indexed identity);

    /// @dev Reverts when a lock is set on no tokens. Use {removeLockup} to end one.
    error LockupModule_ZeroAmount();

    /// @dev Reverts when the release date has already passed.
    /// @param releaseAt timestamp that was given, in seconds
    error LockupModule_ReleaseNotInTheFuture(uint256 releaseAt);

    /// @dev Reverts when the identity has no lock to end, or its lock has ended already.
    /// @param identity ONCHAINID that was given
    error LockupModule_NothingLocked(address identity);

    /// @custom:storage-location erc7201:erc3643.storage.LockupModule
    struct LockupStorage {
        /// The lock of each identity, scoped by the bind nonce so an unbind discards them all.
        mapping(address compliance => mapping(uint256 nonce => mapping(address identity => Lockup))) lockups;
    }

    // keccak256(abi.encode(uint256(keccak256("erc3643.storage.LockupModule")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant _LOCKUP_STORAGE_LOCATION =
        0x88f795723ca8203c1f7daec43bc9c48e0def3cdb342970e2bbea1f1296227600;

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

    /// @dev Locks an amount for the calling compliance, replacing the identity's current lock. Several locks fit in
    ///  one call through `multicall`. Emits `LockupSet`.
    /// @param _identity ONCHAINID whose tokens are locked
    /// @param _lockedAmount amount to keep, which may exceed what the identity owns today
    /// @param _releaseAt timestamp at which the tokens are free again, in seconds
    function setLockup(address _identity, uint256 _lockedAmount, uint256 _releaseAt) external onlyComplianceCall {
        require(_identity != address(0), ErrorsLib.ZeroAddress());
        require(_lockedAmount != 0, LockupModule_ZeroAmount());
        require(_releaseAt > block.timestamp, LockupModule_ReleaseNotInTheFuture(_releaseAt));

        _getLockupStorage().lockups[msg.sender][getNonce(msg.sender)][_identity] =
            Lockup({ amount: _lockedAmount, releaseAt: _releaseAt });
        emit LockupSet(msg.sender, _identity, _lockedAmount, _releaseAt);
    }

    /// @dev Ends an identity's lock before its release date. Emits `LockupRemoved`.
    /// @param _identity ONCHAINID to release
    function removeLockup(address _identity) external onlyComplianceCall {
        require(lockedAmountOf(msg.sender, _identity) != 0, LockupModule_NothingLocked(_identity));

        delete _getLockupStorage().lockups[msg.sender][getNonce(msg.sender)][_identity];
        emit LockupRemoved(msg.sender, _identity);
    }

    /// @inheritdoc IModule
    /// @dev What the sender owns, less what open validations already promise out and less what is locked. No limit on
    ///  a mint, a burn or a relocation between one identity's wallets.
    function allowedAmount(TransferContext calldata _context) external view override returns (uint256) {
        bool isMint = _context.fromIdentity == address(0);
        bool isBurn = _context.toIdentity == address(0);
        bool isRelocation = _context.fromIdentity == _context.toIdentity;
        if (isMint || isBurn || isRelocation) return type(uint256).max;

        uint256 lockedAmount = lockedAmountOf(_context.compliance, _context.fromIdentity);
        if (lockedAmount == 0) return type(uint256).max;

        IComplianceLedger ledger = IComplianceLedger(_context.compliance);
        uint256 position = ledger.positionOf(_context.fromIdentity);
        uint256 notPromised = Math.saturatingSub(position, ledger.pendingOutOf(_context.fromIdentity));
        return Math.saturatingSub(notPromised, lockedAmount);
    }

    /// @dev The lock recorded for an identity, ended or not.
    /// @param _compliance compliance to look up
    /// @param _identity ONCHAINID to look up
    /// @return amount amount kept until the release
    /// @return releaseAt timestamp of the release, in seconds; zero when no lock was set
    function lockupOf(address _compliance, address _identity)
        external
        view
        returns (uint256 amount, uint256 releaseAt)
    {
        Lockup storage lockup = _getLockupStorage().lockups[_compliance][getNonce(_compliance)][_identity];
        return (lockup.amount, lockup.releaseAt);
    }

    /// @inheritdoc IModule
    function moduleTypes() external pure returns (ModuleType[] memory types) {
        types = new ModuleType[](1);
        types[0] = ModuleType.RULE;
    }

    /// @inheritdoc IModule
    /// @dev Binds anywhere. Nobody is locked until the owner says so.
    function isPlugAndPlay() external pure returns (bool) {
        return true;
    }

    /// @inheritdoc IModule
    function canComplianceBind(address) external pure returns (bool) {
        return true;
    }

    /// @inheritdoc IModule
    function name() external pure returns (string memory) {
        return "LockupModule";
    }

    /// @dev What is locked now for an identity: zero from the release date on.
    /// @param _compliance compliance to look up
    /// @param _identity ONCHAINID to look up
    /// @return amount of tokens the identity cannot sell
    function lockedAmountOf(address _compliance, address _identity) public view returns (uint256) {
        Lockup storage lockup = _getLockupStorage().lockups[_compliance][getNonce(_compliance)][_identity];
        bool isReleased = block.timestamp >= lockup.releaseAt;
        return isReleased ? 0 : lockup.amount;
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

    /// @dev Resolves the ERC-7201 namespaced storage of this module.
    function _getLockupStorage() private pure returns (LockupStorage storage $) {
        assembly ("memory-safe") {
            $.slot := _LOCKUP_STORAGE_LOCATION
        }
    }

}
