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
import { IModule } from "@trex/contracts/compliance/modular/modules/IModule.sol";
import { ErrorsLib } from "@trex/contracts/libraries/ErrorsLib.sol";
import { SupplyLimitModule } from "contracts/modules/SupplyLimitModule.sol";

import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { ModuleSuiteTest } from "test/helpers/ModuleSuiteTest.sol";

contract SupplyLimitModuleTest is ModuleSuiteTest {

    uint256 internal constant SUPPLY_LIMIT = 1000;

    SupplyLimitModule internal supplyLimitModule;

    function setUp() public override {
        super.setUp();
        supplyLimitModule = SupplyLimitModule(module);
    }

    // ==== setSupplyLimit Tests ====

    function test_setSupplyLimit_Success_WhenCalledThroughTheCompliance() public {
        _bindModule();
        vm.expectEmit(module);
        emit SupplyLimitModule.SupplyLimitSet(address(boundCompliance), SUPPLY_LIMIT);

        _callModule(abi.encodeCall(SupplyLimitModule.setSupplyLimit, (SUPPLY_LIMIT)));

        assertEq(supplyLimitModule.supplyLimitOf(address(boundCompliance)), SUPPLY_LIMIT);
    }

    function test_setSupplyLimit_RevertWhen_CalledDirectly() public {
        vm.prank(deployer);
        vm.expectRevert(ErrorsLib.OnlyBoundComplianceCanCall.selector);
        supplyLimitModule.setSupplyLimit(SUPPLY_LIMIT);
    }

    function test_removeModule_Success_WhenTheLimitIsDiscarded() public {
        _bindWithLimit();
        _removeModule();
        assertEq(supplyLimitModule.supplyLimitOf(address(boundCompliance)), 0);

        _bindModule();

        assertEq(supplyLimitModule.supplyLimitOf(address(boundCompliance)), 0);
        _expectMintRefused(bob, 1);

        _callModule(abi.encodeCall(SupplyLimitModule.setSupplyLimit, (SUPPLY_LIMIT)));
        _mint(bob, 1);
    }

    // ==== Mint Tests ====

    function test_mint_Success_WhenItReachesTheLimitExactly() public {
        _bindWithLimit();

        _mint(bob, SUPPLY_LIMIT);

        assertEq(token.totalSupply(), SUPPLY_LIMIT);
    }

    function test_mint_RevertWhen_ItPassesTheLimitByOne() public {
        _bindWithLimit();
        _mint(alice, SUPPLY_LIMIT - 1);

        _expectMintRefused(bob, 2);
    }

    function test_mint_RevertWhen_TheLimitWasNeverSet() public {
        _bindModule();
        _expectMintRefused(bob, 1);
    }

    function test_mint_Success_WhenABurnGaveTheRoomBack() public {
        _bindWithLimit();
        _mint(bob, SUPPLY_LIMIT);
        _burn(bob, 400);

        _mint(alice, 400);

        assertEq(token.totalSupply(), SUPPLY_LIMIT);
        _expectMintRefused(alice, 1);
    }

    /// @notice Tokens on a satellite chain still exist, so they keep taking their room.
    function test_mint_RevertWhen_TheSupplyIsOnASatellite() public {
        _bindWithLimit();
        _fundAliceSatellite(SUPPLY_LIMIT);
        assertEq(token.balanceOf(alice), 0);

        _expectMintRefused(bob, 1);
    }

    function test_mint_RevertWhen_TheLimitWasLoweredUnderTheSupply() public {
        _bindWithLimit();
        _mint(bob, SUPPLY_LIMIT);
        _callModule(abi.encodeCall(SupplyLimitModule.setSupplyLimit, (SUPPLY_LIMIT / 2)));

        _expectMintRefused(bob, 1);

        _transfer(bob, alice, SUPPLY_LIMIT);
        assertEq(token.balanceOf(alice), SUPPLY_LIMIT, "tokens already issued still move");
    }

    function testFuzz_allowedAmount_IsTheRoomLeft(uint256 supply, uint256 limit) public {
        supply = bound(supply, 0, type(uint128).max);
        limit = bound(limit, 0, type(uint128).max);
        _mint(bob, supply);
        _bindModuleWith(abi.encodeCall(SupplyLimitModule.setSupplyLimit, (limit)));

        uint256 allowed =
            supplyLimitModule.allowedAmount(_context(IIdentity(address(0)), bobIdentity, 1, MovementKindLib.MINT));

        uint256 roomLeft = limit > supply ? limit - supply : 0;
        assertEq(allowed, roomLeft);
    }

    // ==== Movements that change no supply ====

    function test_transfer_Success_WhenTheSupplyIsAtTheLimit() public {
        _bindWithLimit();
        _mint(bob, SUPPLY_LIMIT);

        _transfer(bob, alice, 600);

        assertEq(token.balanceOf(alice), 600);
    }

    function test_requestTransferValidation_Success_WhenTheSupplyIsAtTheLimit() public {
        _bindWithLimit();
        _fundAliceSatellite(SUPPLY_LIMIT);

        uint256 validationId = _issueAliceToBob(1, SUPPLY_LIMIT);

        assertEq(boundCompliance.validationOf(validationId).amountMax, SUPPLY_LIMIT, "not narrowed");
    }

    function test_allowedAmount_HasNoLimit_WhenTheKindIsUnknown() public {
        _bindWithLimit();
        IModule.TransferContext memory ctx = _context(aliceIdentity, bobIdentity, 1, UNKNOWN_KIND);
        assertEq(supplyLimitModule.allowedAmount(ctx), NO_LIMIT);
    }

    // ==== Helpers ====

    function _bindWithLimit() private {
        _bindModuleWith(abi.encodeCall(SupplyLimitModule.setSupplyLimit, (SUPPLY_LIMIT)));
    }

    // ==== Suite hooks ====

    function _newImplementation() internal override returns (address) {
        return address(new SupplyLimitModule());
    }

    function _expectedName() internal pure override returns (string memory) {
        return "SupplyLimitModule";
    }

    function _expectedTypes() internal pure override returns (IModule.ModuleType[] memory) {
        return _oneType(IModule.ModuleType.RULE);
    }

}
