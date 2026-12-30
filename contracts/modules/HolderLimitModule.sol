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

import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import { IComplianceLedger } from "@trex/contracts/compliance/modular/IComplianceLedger.sol";
import { IModularCompliance } from "@trex/contracts/compliance/modular/IModularCompliance.sol";
import { AbstractModuleUpgradeable } from "@trex/contracts/compliance/modular/modules/AbstractModuleUpgradeable.sol";
import { IModule } from "@trex/contracts/compliance/modular/modules/IModule.sol";
import { ErrorsLib } from "@trex/contracts/libraries/ErrorsLib.sol";
import {
    AccessManagedOwnableBase,
    AccessManagedOwnableUpgradeable
} from "@trex/contracts/utils/AccessManagedOwnableUpgradeable.sol";

/// @title HolderLimitModule
/// @dev Caps how many identities may own the token at once, per compliance. An investor counts once, whatever the
/// number of wallets and chains they hold on.
///
/// The module keeps the count, so it must see every movement from the first mint: it binds only while the token has
/// no supply. Removing it from a circulating token is final for the same reason. Settle or discard every open
/// validation before binding: the compliance does not publish them, so the module cannot check it.
///
/// A cross-chain validation toward an identity that has no place is refused. The satellite executes it later, and
/// nothing on the ledger counts the new holders that open validations would add, so several could pass the cap
/// together. A new investor enters on this chain. A holder who sells everything while an open validation still
/// promises them tokens keeps their place. The count can still pass the cap through what no rule may refuse: a
/// forced transfer, a settlement that lands after its validation was discarded, or one whose receiving wallet
/// changed identity in the meantime.
contract HolderLimitModule is AbstractModuleUpgradeable, AccessManagedOwnableUpgradeable {

    /// @dev Emitted when the cap of a compliance changes.
    /// @param compliance compliance the cap belongs to
    /// @param holderLimit largest number of identities that may own the token
    event HolderLimitSet(address indexed compliance, uint256 holderLimit);

    /// @custom:storage-location erc7201:erc3643.storage.HolderLimitModule
    struct HolderLimitStorage {
        /// The cap per compliance, scoped by the bind nonce so an unbind discards it. Zero means the cap was never
        /// set, which refuses every new holder: bind with `addAndSetModule`.
        mapping(address compliance => mapping(uint256 nonce => uint256)) holderLimit;
        /// How many identities own the token, or are promised some by an open validation. One whose promise was
        /// discarded stays counted until its next movement.
        mapping(address compliance => mapping(uint256 nonce => uint256)) holderCount;
        /// The identities the count includes.
        mapping(address compliance => mapping(uint256 nonce => mapping(address identity => bool))) countedHolders;
    }

    // keccak256(abi.encode(uint256(keccak256("erc3643.storage.HolderLimitModule")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant _HOLDER_LIMIT_STORAGE_LOCATION =
        0x17b624524bebcb13e2ebb0f855076de928b88c19f7685ac306cf40dbe050e300;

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

    /// @dev Sets the cap for the calling compliance. A cap under the current count removes nobody: it refuses new
    ///  holders until enough have left. Emits `HolderLimitSet`.
    /// @param _holderLimit largest number of identities that may own the token
    function setHolderLimit(uint256 _holderLimit) external onlyComplianceCall {
        _getHolderLimitStorage().holderLimit[msg.sender][getNonce(msg.sender)] = _holderLimit;
        emit HolderLimitSet(msg.sender, _holderLimit);
    }

    /// @inheritdoc IModule
    /// @dev Compares each side with the ledger. Every kind is recorded, an unknown one included: whatever moved the
    ///  tokens changed who owns them.
    function afterTransfer(TransferContext calldata _context) external override onlyComplianceCall {
        _updateHolder(_context.fromIdentity);
        _updateHolder(_context.toIdentity);
    }

    /// @inheritdoc IModule
    /// @dev Only a new holder is limited. Someone who already owns the token never changes the count by receiving.
    function allowedAmount(TransferContext calldata _context) external view override returns (uint256) {
        bool isBurn = _context.toIdentity == address(0);
        if (isBurn || isHolder(_context.compliance, _context.toIdentity)) return type(uint256).max;
        if (_context.isIssuance) return 0;

        bool roomForOneMore = holderCountOf(_context.compliance) < holderLimitOf(_context.compliance);
        if (roomForOneMore) return type(uint256).max;

        return _senderLeavesTheirPlace(_context) ? _context.amountMax : 0;
    }

    /// @inheritdoc IModule
    function moduleTypes() external pure returns (ModuleType[] memory types) {
        types = new ModuleType[](2);
        types[0] = ModuleType.RULE;
        types[1] = ModuleType.TRACKER;
    }

    /// @inheritdoc IModule
    /// @dev Never: the holders of a circulating token would be missing from the count.
    function isPlugAndPlay() external pure returns (bool) {
        return false;
    }

    /// @inheritdoc IModule
    /// @dev Suitable while the token has no supply. The factory binds modules while the compliance is still being
    ///  constructed, before its token exists, so neither has code to ask yet. Both are suitable: a token that has
    ///  supply can never move to another compliance.
    function canComplianceBind(address _compliance) external view returns (bool) {
        bool complianceIsUnderConstruction = _compliance.code.length == 0;
        if (complianceIsUnderConstruction) return true;

        address token = IModularCompliance(_compliance).getTokenBound();
        bool tokenIsNotDeployed = token.code.length == 0;
        if (tokenIsNotDeployed) return true;

        return IERC20(token).totalSupply() == 0;
    }

    /// @inheritdoc IModule
    function name() external pure returns (string memory) {
        return "HolderLimitModule";
    }

    /// @dev The cap configured for `_compliance`.
    /// @param _compliance compliance to look up
    /// @return largest number of identities that may own the token
    function holderLimitOf(address _compliance) public view returns (uint256) {
        return _getHolderLimitStorage().holderLimit[_compliance][getNonce(_compliance)];
    }

    /// @dev How many identities own the token of `_compliance`, or are promised some by an open validation. One whose
    ///  promise was discarded stays counted until its next movement.
    /// @param _compliance compliance to look up
    /// @return number of identities that take a place under the cap
    function holderCountOf(address _compliance) public view returns (uint256) {
        return _getHolderLimitStorage().holderCount[_compliance][getNonce(_compliance)];
    }

    /// @dev Whether `_identity` is counted as a holder.
    /// @param _compliance compliance to look up
    /// @param _identity ONCHAINID to look up
    /// @return true when the identity takes a place under the cap
    function isHolder(address _compliance, address _identity) public view returns (bool) {
        return _getHolderLimitStorage().countedHolders[_compliance][getNonce(_compliance)][_identity];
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

    /// @dev Counts `_identity` in or out when what the ledger says differs from what was counted. Reading the
    ///  position, rather than adding and subtracting amounts, keeps the count right after a zero-amount movement.
    ///
    ///  An identity that sold everything keeps its place while an open validation still promises it tokens: nothing
    ///  can refuse that settlement. No module is told when a validation is discarded or resolved by hand, so the
    ///  place is freed by the next movement of that identity, a zero-amount transfer included.
    function _updateHolder(address _identity) private {
        if (_identity == address(0)) return;

        HolderLimitStorage storage $ = _getHolderLimitStorage();
        uint256 nonce = getNonce(msg.sender);
        IComplianceLedger ledger = IComplianceLedger(msg.sender);
        bool holdsAPlace = ledger.positionOf(_identity) != 0 || ledger.pendingInOf(_identity) != 0;
        bool isCounted = $.countedHolders[msg.sender][nonce][_identity];
        if (holdsAPlace == isCounted) return;

        $.countedHolders[msg.sender][nonce][_identity] = holdsAPlace;
        if (holdsAPlace) $.holderCount[msg.sender][nonce]++;
        else $.holderCount[msg.sender][nonce]--;
    }

    /// @dev At the cap, a holder may still sell everything to one new investor: one leaves as the other enters. Not
    ///  when the count is already over the cap, where every departure has to bring it down, nor when an open
    ///  validation will bring the sender back.
    function _senderLeavesTheirPlace(TransferContext calldata _context) private view returns (bool) {
        bool isMint = _context.fromIdentity == address(0);
        if (isMint) return false;

        bool overTheLimit = holderCountOf(_context.compliance) > holderLimitOf(_context.compliance);
        if (overTheLimit) return false;

        IComplianceLedger ledger = IComplianceLedger(_context.compliance);
        bool isPromisedTokens = ledger.pendingInOf(_context.fromIdentity) != 0;
        if (isPromisedTokens) return false;

        return _context.amountMax == ledger.positionOf(_context.fromIdentity);
    }

    /// @dev Resolves the ERC-7201 namespaced storage of this module.
    function _getHolderLimitStorage() private pure returns (HolderLimitStorage storage $) {
        assembly ("memory-safe") {
            $.slot := _HOLDER_LIMIT_STORAGE_LOCATION
        }
    }

}
