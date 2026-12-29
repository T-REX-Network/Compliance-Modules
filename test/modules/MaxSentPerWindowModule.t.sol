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
import { MaxSentPerWindowModule } from "contracts/modules/MaxSentPerWindowModule.sol";

import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { ModuleSuiteTest } from "test/helpers/ModuleSuiteTest.sol";

contract MaxSentPerWindowModuleTest is ModuleSuiteTest {

    uint256 internal constant MAX_SENT = 1000;
    uint256 internal constant DURATION = 30 days;
    uint256 internal constant POSITION = 5000;

    MaxSentPerWindowModule internal maxSentModule;

    function setUp() public override {
        super.setUp();
        maxSentModule = MaxSentPerWindowModule(module);
    }

    // ==== setWindow Tests ====

    function test_setWindow_Success_WhenCalledThroughTheCompliance() public {
        _bindModule();
        vm.expectEmit(module);
        emit MaxSentPerWindowModule.WindowSet(address(boundCompliance), MAX_SENT, DURATION);

        _callModule(abi.encodeCall(MaxSentPerWindowModule.setWindow, (MAX_SENT, DURATION)));

        (uint256 maxSent, uint256 duration) = maxSentModule.windowOf(address(boundCompliance));
        assertEq(maxSent, MAX_SENT);
        assertEq(duration, DURATION);
    }

    function test_setWindow_RevertWhen_TheDurationIsZero() public {
        _bindModule();
        vm.expectRevert(MaxSentPerWindowModule.MaxSentPerWindowModule_ZeroDuration.selector);
        _callModule(abi.encodeCall(MaxSentPerWindowModule.setWindow, (MAX_SENT, 0)));
    }

    function test_setWindow_RevertWhen_CalledDirectly() public {
        vm.prank(deployer);
        vm.expectRevert(ErrorsLib.OnlyBoundComplianceCanCall.selector);
        maxSentModule.setWindow(MAX_SENT, DURATION);
    }

    function test_setWindow_Success_WhenAnOpenWindowTakesTheNewLimit() public {
        _bindAndFundAlice();
        _transfer(alice, bob, 600);

        _callModule(abi.encodeCall(MaxSentPerWindowModule.setWindow, (500, DURATION)));

        assertEq(_sentByAlice(), 600);
        _expectTransferRefused(alice, bob, 1);
    }

    function test_removeModule_Success_WhenTheRuleAndCountsAreDiscarded() public {
        _bindAndFundAlice();
        _transfer(alice, bob, 600);
        _removeModule();
        _bindModule();

        assertEq(_sentByAlice(), 0);
        _expectTransferRefused(alice, bob, 1);

        _callModule(abi.encodeCall(MaxSentPerWindowModule.setWindow, (MAX_SENT, DURATION)));
        _transfer(alice, bob, MAX_SENT);
        assertEq(_sentByAlice(), MAX_SENT);
    }

    function test_afterTransfer_RevertWhen_CalledDirectly() public {
        vm.expectRevert(ErrorsLib.OnlyBoundComplianceCanCall.selector);
        maxSentModule.afterTransfer(_context(aliceIdentity, bobIdentity, 1, MovementKindLib.TRANSFER));
    }

    // ==== Window Tests ====

    function test_transfer_RevertWhen_TheWindowIsUsedUp() public {
        _bindAndFundAlice();
        _transfer(alice, bob, 600);

        _expectTransferRefused(alice, bob, 401);

        _transfer(alice, charlie, 400);
        assertEq(_sentByAlice(), MAX_SENT);
        _expectTransferRefused(alice, bob, 1);
    }

    /// @notice The window runs from the first transfer; a later one inside it does not extend it.
    function test_transfer_Success_WhenTheWindowHasClosed() public {
        _bindAndFundAlice();
        uint256 openedAt = block.timestamp;
        _transfer(alice, bob, 600);
        vm.warp(openedAt + DURATION / 2);
        _transfer(alice, bob, 400);

        vm.warp(openedAt + DURATION - 1);
        _expectTransferRefused(alice, bob, 1);

        vm.warp(openedAt + DURATION);
        assertEq(_sentByAlice(), 0);
        _transfer(alice, bob, MAX_SENT);
        assertEq(_sentByAlice(), MAX_SENT);
    }

    function test_transfer_RevertWhen_ASecondWalletSharesTheWindow() public {
        _bindAndFundAlice();
        address aliceSecond = _registerSecondWallet(aliceIdentity, "aliceSecond");
        _transfer(alice, aliceSecond, 2000);
        assertEq(_sentByAlice(), 0, "a relocation is not a sale");

        _transfer(alice, bob, MAX_SENT);

        _expectTransferRefused(aliceSecond, bob, 1);
    }

    function test_transfer_Success_WhenEachInvestorHasTheirOwnWindow() public {
        _bindAndFundAlice();
        _transfer(alice, bob, MAX_SENT);

        _transfer(bob, charlie, MAX_SENT);

        assertEq(token.balanceOf(charlie), MAX_SENT);
    }

    // ==== What does not count ====

    function test_agentMovements_Success_WhenTheyAreNotCounted() public {
        _bindAndFundAlice();

        _mint(alice, 10);
        _burn(alice, 10);
        _forceTransfer(alice, bob, MAX_SENT + 1);
        vm.prank(agent);
        token.recoveryAddress(alice, makeAddr("aliceNew"), address(aliceIdentity));

        assertEq(_sentByAlice(), 0);
    }

    function test_unknownKind_Success_WhenNeitherLimitedNorCounted() public {
        _bindAndFundAlice();
        IModule.TransferContext memory ctx = _context(aliceIdentity, bobIdentity, MAX_SENT + 1, UNKNOWN_KIND);
        assertEq(maxSentModule.allowedAmount(ctx), NO_LIMIT);

        vm.prank(address(boundCompliance));
        maxSentModule.afterTransfer(ctx);

        assertEq(_sentByAlice(), 0);
    }

    // ==== Cross-chain Tests ====

    function test_requestTransferValidation_Success_WhenNarrowedToTheRoomLeft() public {
        _bindWithWindow();
        _fundAliceSatellite(POSITION);

        uint256 first = _issueAliceToBob(1, 600);
        uint256 second = _issueAliceToBob(1, POSITION);

        assertEq(boundCompliance.validationOf(first).amountMax, 600);
        assertEq(boundCompliance.validationOf(second).amountMax, 400, "an open validation takes its room");
        _expectIssuanceRefused(1, 1);
    }

    function test_discardExpiredValidations_Success_WhenTheRoomComesBack() public {
        _bindWithWindow();
        _fundAliceSatellite(POSITION);
        _discardAfterExpiry(_issueAliceToBob(1, MAX_SENT));

        uint256 next = _issueAliceToBob(1, MAX_SENT);

        assertEq(boundCompliance.validationOf(next).amountMax, MAX_SENT);
    }

    function test_handleSettlement_Success_WhenTheExecutedAmountIsCounted() public {
        _bindWithWindow();
        _fundAliceSatellite(POSITION);

        _settleAliceToBob(_issueAliceToBob(1, 600), 250);

        assertEq(_sentByAlice(), 250);
    }

    /// @notice The satellite executed it before the validation was discarded, so it is counted over the limit.
    function test_handleSettlement_Success_WhenALateOnePassesTheLimit() public {
        _bindWithWindow();
        _fundAliceSatellite(POSITION);
        uint256 late = _issueAliceToBob(1, MAX_SENT);
        _discardAfterExpiry(late);
        _settleAliceToBob(_issueAliceToBob(1, MAX_SENT), MAX_SENT);

        _settleAliceToBob(late, MAX_SENT);

        assertEq(_sentByAlice(), 2 * MAX_SENT);
        assertTrue(boundCompliance.isIssuancePaused(polygon), "the breach pauses the chain");
    }

    function testFuzz_transfer_NeverPassesTheLimitInAWindow(uint256[8] memory seeds) public {
        _bindAndFundAlice();
        uint256 windowOpenedAt;
        uint256 sent;
        for (uint256 i = 0; i < seeds.length; i++) {
            vm.warp(block.timestamp + seeds[i] % 20 days);
            bool windowClosed = windowOpenedAt == 0 || block.timestamp >= windowOpenedAt + DURATION;
            if (windowClosed) sent = 0;
            assertEq(_sentByAlice(), sent);

            uint256 amount = (seeds[i] >> 128) % 600;
            if (sent + amount > MAX_SENT) {
                _expectTransferRefused(alice, bob, amount);
                continue;
            }
            _transfer(alice, bob, amount);
            if (windowClosed) windowOpenedAt = block.timestamp;
            sent += amount;
        }
    }

    // ==== Helpers ====

    function _bindWithWindow() private {
        _bindModuleWith(abi.encodeCall(MaxSentPerWindowModule.setWindow, (MAX_SENT, DURATION)));
    }

    function _bindAndFundAlice() private {
        _bindWithWindow();
        _mint(alice, POSITION);
    }

    function _sentByAlice() private view returns (uint256) {
        return maxSentModule.sentInWindow(address(boundCompliance), address(aliceIdentity));
    }

    // ==== Suite hooks ====

    function _newImplementation() internal override returns (address) {
        return address(new MaxSentPerWindowModule());
    }

    function _expectedName() internal pure override returns (string memory) {
        return "MaxSentPerWindowModule";
    }

    function _expectedTypes() internal pure override returns (IModule.ModuleType[] memory types) {
        types = new IModule.ModuleType[](2);
        types[0] = IModule.ModuleType.RULE;
        types[1] = IModule.ModuleType.TRACKER;
    }

}
