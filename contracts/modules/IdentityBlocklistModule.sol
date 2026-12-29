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

import { MovementKindLib } from "@trex/contracts/compliance/modular/MovementKindLib.sol";
import { AbstractModuleUpgradeable } from "@trex/contracts/compliance/modular/modules/AbstractModuleUpgradeable.sol";
import { IModule } from "@trex/contracts/compliance/modular/modules/IModule.sol";
import { ErrorsLib } from "@trex/contracts/libraries/ErrorsLib.sol";
import {
    AccessManagedOwnableBase,
    AccessManagedOwnableUpgradeable
} from "@trex/contracts/utils/AccessManagedOwnableUpgradeable.sol";

/// @title IdentityBlocklistModule
/// @dev Refuses transfers, mints and delegations that involve an identity the issuer has blocked, per compliance.
///
/// Blocking an identity covers every wallet it has, here and on satellites, wallets it links later included, where
/// freezing an address on the token covers that address alone. The issuer keeps the list: no outside screening
/// service is consulted.
///
/// A blocked investor cannot move tokens from this chain to a satellite either. The compliance asks no rule about a
/// delegation, so the module is a `TRACKER` too and reverts when it is told about one, whoever asked for it, an agent
/// included.
///
/// An agent can still burn, recover or force-transfer the tokens, since no rule is asked there. A cross-chain
/// validation issued before the block is not withdrawn: the satellite may execute it until it expires, and its
/// settlement is applied whenever it lands. Neither is a relocation from a satellite wallet to another wallet of the
/// identity refused, here or on a satellite, since the compliance asks no rule about one. The list is about owners:
/// whether a wallet may execute for someone else is a `SPENDER` module's question.
contract IdentityBlocklistModule is AbstractModuleUpgradeable, AccessManagedOwnableUpgradeable {

    /// @dev Emitted when an identity is blocked.
    /// @param compliance compliance the list belongs to
    /// @param identity ONCHAINID that is blocked
    event IdentityBlocked(address indexed compliance, address indexed identity);

    /// @dev Emitted when an identity is taken off the list.
    /// @param compliance compliance the list belongs to
    /// @param identity ONCHAINID that is no longer blocked
    event IdentityUnblocked(address indexed compliance, address indexed identity);

    /// @dev Reverts when the identity is already on the list.
    /// @param identity ONCHAINID that was given
    error IdentityBlocklistModule_AlreadyBlocked(address identity);

    /// @dev Reverts when the identity is not on the list.
    /// @param identity ONCHAINID that was given
    error IdentityBlocklistModule_NotBlocked(address identity);

    /// @dev Reverts when tokens of a blocked identity are sent to a satellite.
    /// @param identity ONCHAINID that is blocked
    error IdentityBlocklistModule_DelegationRefused(address identity);

    /// @custom:storage-location erc7201:erc3643.storage.IdentityBlocklistModule
    struct BlocklistStorage {
        /// The blocked identities, scoped by the bind nonce so an unbind discards the list.
        mapping(address compliance => mapping(uint256 nonce => mapping(address identity => bool))) blockedIdentities;
    }

    // keccak256(abi.encode(uint256(keccak256("erc3643.storage.IdentityBlocklistModule")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant _BLOCKLIST_STORAGE_LOCATION =
        0x6ecb538b28a3db14d7e142921a1cbdd9b60423e5221446eb6b38208458a4bb00;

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

    /// @dev Blocks an identity for the calling compliance. Several fit in one call through `multicall`. Emits
    ///  `IdentityBlocked`.
    /// @param _identity ONCHAINID to block
    function blockIdentity(address _identity) external onlyComplianceCall {
        require(_identity != address(0), ErrorsLib.ZeroAddress());
        require(!isIdentityBlocked(msg.sender, _identity), IdentityBlocklistModule_AlreadyBlocked(_identity));

        _getBlocklistStorage().blockedIdentities[msg.sender][getNonce(msg.sender)][_identity] = true;
        emit IdentityBlocked(msg.sender, _identity);
    }

    /// @dev Takes an identity off the list of the calling compliance. Emits `IdentityUnblocked`.
    /// @param _identity ONCHAINID to unblock
    function unblockIdentity(address _identity) external onlyComplianceCall {
        require(isIdentityBlocked(msg.sender, _identity), IdentityBlocklistModule_NotBlocked(_identity));

        _getBlocklistStorage().blockedIdentities[msg.sender][getNonce(msg.sender)][_identity] = false;
        emit IdentityUnblocked(msg.sender, _identity);
    }

    /// @inheritdoc IModule
    /// @dev Only a delegation is refused here. The other kinds were either judged by {allowedAmount} already or belong
    ///  to an agent, and an unknown one must go through.
    function afterTransfer(TransferContext calldata _context) external view override onlyComplianceCall {
        bool isDelegation = _context.kind == MovementKindLib.DELEGATION;
        if (!isDelegation) return;

        bool holderBlocked = isIdentityBlocked(msg.sender, _context.fromIdentity);
        require(!holderBlocked, IdentityBlocklistModule_DelegationRefused(_context.fromIdentity));
    }

    /// @inheritdoc IModule
    /// @dev Refused when either side is blocked. The zero side of a mint can never be on the list. A burn is not
    ///  limited, so the tokens of a blocked investor can be redeemed.
    function allowedAmount(TransferContext calldata _context) external view override returns (uint256) {
        bool isBurn = _context.toIdentity == address(0);
        if (isBurn) return type(uint256).max;

        bool senderBlocked = isIdentityBlocked(_context.compliance, _context.fromIdentity);
        bool recipientBlocked = isIdentityBlocked(_context.compliance, _context.toIdentity);
        return senderBlocked || recipientBlocked ? 0 : type(uint256).max;
    }

    /// @inheritdoc IModule
    function moduleTypes() external pure returns (ModuleType[] memory types) {
        types = new ModuleType[](2);
        types[0] = ModuleType.RULE;
        types[1] = ModuleType.TRACKER;
    }

    /// @inheritdoc IModule
    /// @dev Binds anywhere, with an empty list that refuses nobody.
    function isPlugAndPlay() external pure returns (bool) {
        return true;
    }

    /// @inheritdoc IModule
    function canComplianceBind(address) external pure returns (bool) {
        return true;
    }

    /// @inheritdoc IModule
    function name() external pure returns (string memory) {
        return "IdentityBlocklistModule";
    }

    /// @dev Whether an identity is on the list of `_compliance`.
    /// @param _compliance compliance to look up
    /// @param _identity ONCHAINID to look up
    /// @return true when the identity is on the list
    function isIdentityBlocked(address _compliance, address _identity) public view returns (bool) {
        return _getBlocklistStorage().blockedIdentities[_compliance][getNonce(_compliance)][_identity];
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
    function _getBlocklistStorage() private pure returns (BlocklistStorage storage $) {
        assembly ("memory-safe") {
            $.slot := _BLOCKLIST_STORAGE_LOCATION
        }
    }

}
