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
import { IdentityBlocklistModule } from "contracts/modules/IdentityBlocklistModule.sol";

import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { ModuleSuiteTest } from "test/helpers/ModuleSuiteTest.sol";

contract IdentityBlocklistModuleTest is ModuleSuiteTest {

    uint256 internal constant POSITION = 1000;

    IdentityBlocklistModule internal blocklistModule;

    function setUp() public override {
        super.setUp();
        blocklistModule = IdentityBlocklistModule(module);
        _bindModule();
    }

    // ==== blockIdentity Tests ====

    function test_blockIdentity_Success_WhenCalledThroughTheCompliance() public {
        vm.expectEmit(module);
        emit IdentityBlocklistModule.IdentityBlocked(address(boundCompliance), address(aliceIdentity));

        _blockAlice();

        assertTrue(_isAliceBlocked());
    }

    function test_blockIdentity_RevertWhen_TheIdentityIsZero() public {
        vm.expectRevert(ErrorsLib.ZeroAddress.selector);
        _callModule(abi.encodeCall(IdentityBlocklistModule.blockIdentity, (address(0))));
    }

    function test_blockIdentity_RevertWhen_AlreadyBlocked() public {
        _blockAlice();
        vm.expectRevert(
            abi.encodeWithSelector(
                IdentityBlocklistModule.IdentityBlocklistModule_AlreadyBlocked.selector, address(aliceIdentity)
            )
        );
        _blockAlice();
    }

    function test_blockIdentity_RevertWhen_CalledDirectly() public {
        vm.prank(deployer);
        vm.expectRevert(ErrorsLib.OnlyBoundComplianceCanCall.selector);
        blocklistModule.blockIdentity(address(aliceIdentity));
    }

    // ==== unblockIdentity Tests ====

    function test_unblockIdentity_Success_WhenTransfersResume() public {
        _mint(alice, POSITION);
        _blockAlice();
        vm.expectEmit(module);
        emit IdentityBlocklistModule.IdentityUnblocked(address(boundCompliance), address(aliceIdentity));

        _callModule(abi.encodeCall(IdentityBlocklistModule.unblockIdentity, (address(aliceIdentity))));

        assertFalse(_isAliceBlocked());
        _transfer(alice, bob, POSITION);
        assertEq(token.balanceOf(bob), POSITION);
    }

    function test_unblockIdentity_RevertWhen_NotBlocked() public {
        vm.expectRevert(
            abi.encodeWithSelector(
                IdentityBlocklistModule.IdentityBlocklistModule_NotBlocked.selector, address(aliceIdentity)
            )
        );
        _callModule(abi.encodeCall(IdentityBlocklistModule.unblockIdentity, (address(aliceIdentity))));
    }

    function test_unblockIdentity_RevertWhen_CalledDirectly() public {
        vm.prank(deployer);
        vm.expectRevert(ErrorsLib.OnlyBoundComplianceCanCall.selector);
        blocklistModule.unblockIdentity(address(aliceIdentity));
    }

    function test_removeModule_Success_WhenTheListIsDiscarded() public {
        _blockAlice();
        _removeModule();
        _bindModule();
        assertFalse(_isAliceBlocked());

        _blockAlice();
        assertTrue(_isAliceBlocked());

        _callModule(abi.encodeCall(IdentityBlocklistModule.unblockIdentity, (address(aliceIdentity))));
        assertFalse(_isAliceBlocked());
    }

    // ==== Movement Tests ====

    function test_transfer_RevertWhen_TheSenderIsBlocked() public {
        _mint(alice, POSITION);
        _blockAlice();
        _expectTransferRefused(alice, bob, 1);
    }

    function test_transfer_RevertWhen_TheRecipientIsBlocked() public {
        _mint(bob, POSITION);
        _blockAlice();

        _expectTransferRefused(bob, alice, 1);

        _transfer(bob, charlie, POSITION);
        assertEq(token.balanceOf(charlie), POSITION, "others are not affected");
    }

    function test_transfer_RevertWhen_ABlockedInvestorUsesASecondWallet() public {
        address aliceSecond = _registerSecondWallet(aliceIdentity, "aliceSecond");
        _mint(aliceSecond, POSITION);
        _blockAlice();

        _expectTransferRefused(aliceSecond, bob, 1);
        _expectTransferRefused(aliceSecond, alice, 1);
    }

    function test_mint_RevertWhen_TheRecipientIsBlocked() public {
        _blockAlice();
        _expectMintRefused(alice, 1);
    }

    function test_agentMovements_Success_WhenTheInvestorIsBlocked() public {
        _mint(alice, POSITION);
        _blockAlice();

        _burn(alice, 100);
        _forceTransfer(alice, bob, 200);
        vm.prank(agent);
        token.recoveryAddress(alice, makeAddr("aliceNew"), address(aliceIdentity));

        assertEq(token.balanceOf(makeAddr("aliceNew")), 700);
    }

    function test_allowedAmount_HasNoLimit_WhenTheMovementIsABurn() public {
        _blockAlice();
        IModule.TransferContext memory ctx = _context(aliceIdentity, IIdentity(address(0)), 1, MovementKindLib.BURN);
        assertEq(blocklistModule.allowedAmount(ctx), NO_LIMIT);
    }

    function test_allowedAmount_IsZero_WhenTheKindIsUnknown() public {
        _blockAlice();
        assertEq(blocklistModule.allowedAmount(_context(aliceIdentity, bobIdentity, 1, UNKNOWN_KIND)), 0);
    }

    function test_afterTransfer_Success_WhenTheKindIsUnknown() public {
        _blockAlice();
        vm.prank(address(boundCompliance));
        blocklistModule.afterTransfer(_context(aliceIdentity, aliceIdentity, 1, UNKNOWN_KIND));
    }

    function test_afterTransfer_RevertWhen_CalledDirectly() public {
        vm.expectRevert(ErrorsLib.OnlyBoundComplianceCanCall.selector);
        blocklistModule.afterTransfer(_context(aliceIdentity, aliceIdentity, 1, MovementKindLib.DELEGATION));
    }

    // ==== Cross-chain Tests ====

    /// @notice No rule is asked about a delegation, so the module refuses it when it is told about it.
    function test_delegateOut_RevertWhen_TheHolderIsBlocked() public {
        _mint(alice, POSITION);
        _blockAlice();

        _expectDelegationRefused(alice);
        _expectDelegationRefused(agent);

        assertEq(token.balanceOf(alice), POSITION, "nothing left this chain");
    }

    function test_delegateOut_Success_WhenTheHolderIsNotBlocked() public {
        _mint(alice, POSITION);
        _blockAlice();
        _callModule(abi.encodeCall(IdentityBlocklistModule.unblockIdentity, (address(aliceIdentity))));

        vm.prank(alice);
        token.delegateOut(alice, aliceSat, POSITION);

        assertEq(token.balanceOf(alice), 0);
        assertEq(_position(aliceIdentity), POSITION);
    }

    function test_requestTransferValidation_RevertWhen_TheSenderIsBlocked() public {
        _fundAliceSatellite(POSITION);
        _blockAlice();
        _expectIssuanceRefused(1, POSITION);
    }

    /// @notice Blocking does not reach a satellite that was already told to execute.
    function test_handleSettlement_Success_WhenIssuedBeforeTheBlock() public {
        _fundAliceSatellite(POSITION);
        uint256 validationId = _issueAliceToBob(1, POSITION);
        _blockAlice();

        _settleAliceToBob(validationId, POSITION);

        assertEq(_position(bobIdentity), POSITION);
    }

    // ==== Helpers ====

    function _blockAlice() private {
        _callModule(abi.encodeCall(IdentityBlocklistModule.blockIdentity, (address(aliceIdentity))));
    }

    /// @dev `caller` asks to move Alice's tokens to her satellite wallet.
    function _expectDelegationRefused(address caller) private {
        vm.prank(caller);
        vm.expectRevert(
            abi.encodeWithSelector(
                IdentityBlocklistModule.IdentityBlocklistModule_DelegationRefused.selector, address(aliceIdentity)
            )
        );
        token.delegateOut(alice, aliceSat, POSITION);
    }

    function _isAliceBlocked() private view returns (bool) {
        return blocklistModule.isIdentityBlocked(address(boundCompliance), address(aliceIdentity));
    }

    // ==== Suite hooks ====

    function _newImplementation() internal override returns (address) {
        return address(new IdentityBlocklistModule());
    }

    function _expectedName() internal pure override returns (string memory) {
        return "IdentityBlocklistModule";
    }

    function _expectedTypes() internal pure override returns (IModule.ModuleType[] memory types) {
        types = new IModule.ModuleType[](2);
        types[0] = IModule.ModuleType.RULE;
        types[1] = IModule.ModuleType.TRACKER;
    }

}
