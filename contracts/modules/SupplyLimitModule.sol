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

import { IModularCompliance } from "@trex/contracts/compliance/modular/IModularCompliance.sol";
import { AbstractModuleUpgradeable } from "@trex/contracts/compliance/modular/modules/AbstractModuleUpgradeable.sol";
import { IModule } from "@trex/contracts/compliance/modular/modules/IModule.sol";
import { ErrorsLib } from "@trex/contracts/libraries/ErrorsLib.sol";
import {
    AccessManagedOwnableBase,
    AccessManagedOwnableUpgradeable
} from "@trex/contracts/utils/AccessManagedOwnableUpgradeable.sol";

/// @title SupplyLimitModule
/// @dev Caps how many tokens may exist at once, per compliance. The cap is on the outstanding supply, every chain
/// included: a burn gives its room back, and a transfer never changes it.
///
/// The rule keeps nothing but its cap and reads the supply from the token, so it needs no preset on a live token.
contract SupplyLimitModule is AbstractModuleUpgradeable, AccessManagedOwnableUpgradeable {

    /// @dev Emitted when the cap of a compliance changes.
    /// @param compliance compliance the cap belongs to
    /// @param supplyLimit largest supply the token may reach
    event SupplyLimitSet(address indexed compliance, uint256 supplyLimit);

    /// @custom:storage-location erc7201:erc3643.storage.SupplyLimitModule
    struct SupplyLimitStorage {
        /// The cap per compliance, scoped by the bind nonce so an unbind discards it. Zero means the cap was never
        /// set, which refuses every mint: bind with `addAndSetModule`.
        mapping(address compliance => mapping(uint256 nonce => uint256)) supplyLimit;
    }

    // keccak256(abi.encode(uint256(keccak256("erc3643.storage.SupplyLimitModule")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant _SUPPLY_LIMIT_STORAGE_LOCATION =
        0x4391e1899b31ad9366ab0d106480cab2ff631ae724db037fdf3f2e5aae206900;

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

    /// @dev Sets the cap for the calling compliance. A cap under the current supply stops minting and touches no
    ///  token already issued. Emits `SupplyLimitSet`.
    /// @param _supplyLimit largest supply the token may reach
    function setSupplyLimit(uint256 _supplyLimit) external onlyComplianceCall {
        _getSupplyLimitStorage().supplyLimit[msg.sender][getNonce(msg.sender)] = _supplyLimit;
        emit SupplyLimitSet(msg.sender, _supplyLimit);
    }

    /// @inheritdoc IModule
    /// @dev The room left under the cap on a mint, no limit on anything else.
    function allowedAmount(TransferContext calldata _context) external view override returns (uint256) {
        bool isMint = _context.fromWallet == bytes32(0);
        if (!isMint) return type(uint256).max;

        uint256 currentSupply = IERC20(IModularCompliance(_context.compliance).getTokenBound()).totalSupply();
        uint256 supplyLimit = supplyLimitOf(_context.compliance);
        return currentSupply >= supplyLimit ? 0 : supplyLimit - currentSupply;
    }

    /// @inheritdoc IModule
    function moduleTypes() external pure returns (ModuleType[] memory types) {
        types = new ModuleType[](1);
        types[0] = ModuleType.RULE;
    }

    /// @inheritdoc IModule
    /// @dev Binds anywhere. The token already knows its supply, so there is nothing to set up first.
    function isPlugAndPlay() external pure returns (bool) {
        return true;
    }

    /// @inheritdoc IModule
    function canComplianceBind(address) external pure returns (bool) {
        return true;
    }

    /// @inheritdoc IModule
    function name() external pure returns (string memory) {
        return "SupplyLimitModule";
    }

    /// @dev The cap configured for `_compliance`.
    /// @param _compliance compliance to look up
    /// @return largest supply the token may have
    function supplyLimitOf(address _compliance) public view returns (uint256) {
        return _getSupplyLimitStorage().supplyLimit[_compliance][getNonce(_compliance)];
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
    function _getSupplyLimitStorage() private pure returns (SupplyLimitStorage storage $) {
        assembly ("memory-safe") {
            $.slot := _SUPPLY_LIMIT_STORAGE_LOCATION
        }
    }

}
