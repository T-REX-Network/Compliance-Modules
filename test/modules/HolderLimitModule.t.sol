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

import { ERC3643ErrorsLib } from "@trex/contracts/ERC-3643/ERC3643ErrorsLib.sol";
import { MovementKindLib } from "@trex/contracts/compliance/modular/MovementKindLib.sol";
import { IModule } from "@trex/contracts/compliance/modular/modules/IModule.sol";
import { ErrorsLib } from "@trex/contracts/libraries/ErrorsLib.sol";
import { Token } from "@trex/contracts/token/Token.sol";
import { HolderLimitModule } from "contracts/modules/HolderLimitModule.sol";

import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { ModuleSuiteTest } from "test/helpers/ModuleSuiteTest.sol";

contract HolderLimitModuleTest is ModuleSuiteTest {

    uint256 internal constant HOLDER_LIMIT = 2;

    HolderLimitModule internal holderLimitModule;

    function setUp() public override {
        super.setUp();
        holderLimitModule = HolderLimitModule(module);
    }

    // ==== Binding Tests ====

    function test_addModule_RevertWhen_TheTokenHasSupply() public {
        _mint(bob, 1);
        assertFalse(holderLimitModule.isPlugAndPlay());
        assertFalse(holderLimitModule.canComplianceBind(address(boundCompliance)));

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(ErrorsLib.ComplianceNotSuitableForBindingToModule.selector, module));
        boundCompliance.addModule(module);
    }

    /// @notice A compliance bound to no contract yet is suitable: the token it gets must start with no supply.
    function test_canComplianceBind_Success_WhenTheTokenHasNoCode() public {
        vm.mockCall(address(boundCompliance), abi.encodeWithSignature("getTokenBound()"), abi.encode(address(0)));
        assertTrue(holderLimitModule.canComplianceBind(address(boundCompliance)));
    }

    /// @notice The factory binds the module and sets its limit before the token exists; the first mint is counted.
    function test_deployTREXSuite_Success_WhenTheFactorySetsTheLimit() public {
        bytes[] memory settings = new bytes[](1);
        settings[0] = abi.encodeCall(HolderLimitModule.setHolderLimit, (1));
        Token newToken = _deployTokenWithModule(settings);

        vm.prank(agent);
        newToken.mint(alice, 100);

        address newCompliance = address(newToken.compliance());
        assertEq(holderLimitModule.holderLimitOf(newCompliance), 1);
        assertEq(holderLimitModule.holderCountOf(newCompliance), 1);
        vm.prank(agent);
        vm.expectRevert(ERC3643ErrorsLib.ComplianceNotFollowed.selector);
        newToken.mint(bob, 1);
    }

    // ==== setHolderLimit Tests ====

    function test_setHolderLimit_Success_WhenCalledThroughTheCompliance() public {
        _bindModule();
        vm.expectEmit(module);
        emit HolderLimitModule.HolderLimitSet(address(boundCompliance), HOLDER_LIMIT);

        _callModule(abi.encodeCall(HolderLimitModule.setHolderLimit, (HOLDER_LIMIT)));

        assertEq(holderLimitModule.holderLimitOf(address(boundCompliance)), HOLDER_LIMIT);
    }

    function test_setHolderLimit_RevertWhen_CalledDirectly() public {
        vm.prank(deployer);
        vm.expectRevert(ErrorsLib.OnlyBoundComplianceCanCall.selector);
        holderLimitModule.setHolderLimit(HOLDER_LIMIT);
    }

    function test_removeModule_Success_WhenTheLimitIsDiscarded() public {
        _bindWithLimit(HOLDER_LIMIT);
        _removeModule();
        _bindModule();

        assertEq(holderLimitModule.holderLimitOf(address(boundCompliance)), 0);
        _expectMintRefused(bob, 1);

        _callModule(abi.encodeCall(HolderLimitModule.setHolderLimit, (HOLDER_LIMIT)));
        _mint(bob, 1);
    }

    function test_afterTransfer_RevertWhen_CalledDirectly() public {
        vm.expectRevert(ErrorsLib.OnlyBoundComplianceCanCall.selector);
        holderLimitModule.afterTransfer(_context(aliceIdentity, bobIdentity, 1, MovementKindLib.TRANSFER));
    }

    // ==== Limit Tests ====

    function test_mint_RevertWhen_OneHolderTooMany() public {
        _bindWithLimit(HOLDER_LIMIT);
        _mint(alice, 100);
        _mint(bob, 100);
        assertEq(_holderCount(), 2);

        _expectMintRefused(charlie, 1);

        _mint(bob, 50);
        assertEq(_holderCount(), 2, "someone who holds already may receive more");
    }

    function test_transfer_RevertWhen_ItAddsAHolderAtTheLimit() public {
        _bindAtTheLimit();

        _expectTransferRefused(alice, charlie, 99);

        _transfer(alice, bob, 99);
        assertEq(_holderCount(), 2);
    }

    /// @notice The whole position changes hands: one holder leaves as the other enters.
    function test_transfer_Success_WhenTheSenderLeavesTheirPlace() public {
        _bindAtTheLimit();

        _transfer(alice, charlie, 100);

        assertEq(_holderCount(), 2);
        assertFalse(holderLimitModule.isHolder(address(boundCompliance), address(aliceIdentity)));
        assertTrue(holderLimitModule.isHolder(address(boundCompliance), address(charlieIdentity)));
    }

    function test_transfer_RevertWhen_TheSenderLeavesButTheCountIsOverTheLimit() public {
        _bindAtTheLimit();
        _callModule(abi.encodeCall(HolderLimitModule.setHolderLimit, (1)));

        _expectTransferRefused(alice, charlie, 100);

        _transfer(alice, bob, 100);
        assertEq(_holderCount(), 1, "selling to a holder brings the count down");
    }

    function test_burn_Success_WhenAPlaceIsFreed() public {
        _bindAtTheLimit();
        _burn(bob, 100);
        assertEq(_holderCount(), 1);

        _mint(charlie, 1);

        assertEq(_holderCount(), 2);
    }

    function test_allowedAmount_HasNoLimit_WhenTheMovementIsABurn() public {
        _bindAtTheLimit();
        IModule.TransferContext memory ctx = _context(aliceIdentity, IIdentity(address(0)), 1, MovementKindLib.BURN);
        assertEq(holderLimitModule.allowedAmount(ctx), NO_LIMIT);
    }

    // ==== What counts as one holder ====

    function test_transfer_Success_WhenASecondWalletAddsNoHolder() public {
        _bindAtTheLimit();
        address aliceSecond = _registerSecondWallet(aliceIdentity, "aliceSecond");

        _transfer(alice, aliceSecond, 40);

        assertEq(_holderCount(), 2);
    }

    function test_transfer_Success_WhenAZeroAmountAddsNoHolder() public {
        _bindWithLimit(HOLDER_LIMIT);
        _mint(alice, 100);

        _transfer(alice, charlie, 0);

        assertEq(_holderCount(), 1);
    }

    /// @notice No rule is asked about a forced transfer, so it can pass the limit; the count still has to follow.
    function test_forcedTransfer_Success_WhenTheCountPassesTheLimit() public {
        _bindAtTheLimit();

        _forceTransfer(alice, charlie, 40);

        assertEq(_holderCount(), 3);
    }

    function test_recoveryAddress_Success_WhenTheInvestorStaysOneHolder() public {
        _bindAtTheLimit();

        vm.prank(agent);
        token.recoveryAddress(alice, makeAddr("aliceNew"), address(aliceIdentity));

        assertEq(_holderCount(), 2);
    }

    function test_afterTransfer_Success_WhenAnUnknownKindIsCounted() public {
        _bindWithLimit(HOLDER_LIMIT);
        vm.mockCall(
            address(boundCompliance),
            abi.encodeWithSignature("positionOf(address)", address(charlieIdentity)),
            abi.encode(uint256(5))
        );

        vm.prank(address(boundCompliance));
        holderLimitModule.afterTransfer(_context(aliceIdentity, charlieIdentity, 5, UNKNOWN_KIND));

        assertTrue(holderLimitModule.isHolder(address(boundCompliance), address(charlieIdentity)));
    }

    // ==== Cross-chain Tests ====

    function test_requestTransferValidation_RevertWhen_TheRecipientOwnsNothing() public {
        _bindWithLimit(10);
        _fundAliceSatellite(100);

        _expectIssuanceRefused(1, 50);
    }

    function test_handleSettlement_Success_WhenTheLastHolderPositionMoves() public {
        _bindWithLimit(HOLDER_LIMIT);
        _fundAliceSatellite(100);
        _mint(bob, 1);

        _settleAliceToBob(_issueAliceToBob(1, 100), 100);

        assertEq(_holderCount(), 1);
        assertFalse(holderLimitModule.isHolder(address(boundCompliance), address(aliceIdentity)));
    }

    /// @notice An open validation keeps the recipient's place, sold out or not: nobody else can take it.
    function test_handleSettlement_Success_WhenTheRecipientSoldEverythingMeanwhile() public {
        _bindWithLimit(HOLDER_LIMIT);
        _fundAliceSatellite(100);
        _mint(bob, 1);
        uint256 validationId = _issueAliceToBob(1, 50);

        _expectTransferRefused(bob, charlie, 1);
        _transfer(bob, alice, 1);
        _expectMintRefused(charlie, 1);
        _settleAliceToBob(validationId, 50);

        assertEq(_holderCount(), HOLDER_LIMIT);
    }

    /// @notice No module is told about a discard: a zero-amount transfer gives the place back.
    function test_discardExpiredValidations_Success_WhenAZeroTransferFreesThePlace() public {
        _bindWithLimit(HOLDER_LIMIT);
        _fundAliceSatellite(100);
        _mint(bob, 1);
        uint256 validationId = _issueAliceToBob(1, 50);
        _transfer(bob, alice, 1);
        _discardAfterExpiry(validationId);
        assertEq(_holderCount(), 2);

        _transfer(bob, bob, 0);

        assertEq(_holderCount(), 1);
    }

    /// @notice The satellite executed it before the discard, and Bob's place was given away since.
    function test_handleSettlement_Success_WhenALateOnePassesTheLimit() public {
        _bindWithLimit(HOLDER_LIMIT);
        _fundAliceSatellite(100);
        _mint(bob, 1);
        uint256 validationId = _issueAliceToBob(1, 50);
        _discardAfterExpiry(validationId);
        _transfer(bob, charlie, 1);

        _settleAliceToBob(validationId, 50);

        assertEq(_holderCount(), 3, "over the limit, and counted");
    }

    // ==== The count against the ledger ====

    function testFuzz_holderCount_MatchesTheLedger(uint256[12] memory seeds) public {
        _bindWithLimit(type(uint256).max);
        address[3] memory wallets = [alice, bob, charlie];
        for (uint256 i = 0; i < seeds.length; i++) {
            address from = wallets[seeds[i] % 3];
            address to = wallets[(seeds[i] >> 8) % 3];
            uint256 action = (seeds[i] >> 16) % 4;
            uint256 balance = token.balanceOf(from);
            // Half of the movements empty the wallet, which is where the count changes.
            uint256 amount = (seeds[i] >> 24) % 2 == 0 ? balance : (seeds[i] >> 32) % (balance + 1);

            if (action == 0) _mint(to, (seeds[i] >> 32) % 1000);
            if (action == 1) _burn(from, amount);
            if (action == 2) _transfer(from, to, amount);
            if (action == 3) _forceTransfer(from, to, amount);

            assertEq(_holderCount(), _holdersOnTheLedger(), "count");
        }
    }

    /// @notice Whatever investors do while validations open and settle, the holders never pass the limit. No agent forces
    ///         a movement here, and no validation settles after a discard: those two may pass it.
    function testFuzz_holders_StayWithinTheLimit(uint256[16] memory seeds) public {
        _bindWithLimit(HOLDER_LIMIT);
        _fundAliceSatellite(1000);
        _mint(bob, 100);
        address[3] memory wallets = [alice, bob, charlie];
        uint256 openValidation;
        for (uint256 i = 0; i < seeds.length; i++) {
            address from = wallets[seeds[i] % 3];
            address to = wallets[(seeds[i] >> 8) % 3];
            uint256 action = (seeds[i] >> 16) % 5;
            uint256 balance = token.balanceOf(from);
            bool hasOpenValidation = openValidation != 0;

            if (action == 0) _tryMint(to, 10);
            if (action == 1) _burn(from, balance);
            if (action == 2) _tryTransfer(from, to, balance);
            if (action == 3 && hasOpenValidation) {
                _settleAliceToBob(openValidation, 1);
                openValidation = 0;
            }
            if (action == 4 && !hasOpenValidation) openValidation = _tryIssueAliceToBob();

            assertLe(_holdersOnTheLedger(), HOLDER_LIMIT, "holders");
            assertGe(_holderCount(), _holdersOnTheLedger(), "every holder is counted");
        }
    }

    // ==== Helpers ====

    /// @dev Mints unless the limit refuses it.
    function _tryMint(address to, uint256 amount) private {
        vm.prank(agent);
        try token.mint(to, amount) { }
        catch (bytes memory reason) {
            assertEq(bytes4(reason), ERC3643ErrorsLib.ComplianceNotFollowed.selector, "refused by the limit only");
        }
    }

    /// @dev Transfers unless the limit refuses it.
    function _tryTransfer(address from, address to, uint256 amount) private {
        vm.prank(from);
        try token.transfer(to, amount) { }
        catch (bytes memory reason) {
            assertEq(bytes4(reason), ERC3643ErrorsLib.ComplianceNotFollowed.selector, "refused by the limit only");
        }
    }

    /// @dev Issues unless Bob owns nothing. Returns 0 when it was refused.
    function _tryIssueAliceToBob() private returns (uint256) {
        bool isBobAHolder = holderLimitModule.isHolder(address(boundCompliance), address(bobIdentity));
        return isBobAHolder ? _issueAliceToBob(1, 1) : 0;
    }

    function _bindWithLimit(uint256 limit) private {
        _bindModuleWith(abi.encodeCall(HolderLimitModule.setHolderLimit, (limit)));
    }

    /// @dev Alice and Bob hold 100 each and take the two places.
    function _bindAtTheLimit() private {
        _bindWithLimit(HOLDER_LIMIT);
        _mint(alice, 100);
        _mint(bob, 100);
    }

    function _holderCount() private view returns (uint256) {
        return holderLimitModule.holderCountOf(address(boundCompliance));
    }

    function _holdersOnTheLedger() private view returns (uint256 holders) {
        if (_position(aliceIdentity) != 0) holders++;
        if (_position(bobIdentity) != 0) holders++;
        if (_position(charlieIdentity) != 0) holders++;
    }

    // ==== Suite hooks ====

    function _newImplementation() internal override returns (address) {
        return address(new HolderLimitModule());
    }

    function _expectedName() internal pure override returns (string memory) {
        return "HolderLimitModule";
    }

    function _expectedTypes() internal pure override returns (IModule.ModuleType[] memory types) {
        types = new IModule.ModuleType[](2);
        types[0] = IModule.ModuleType.RULE;
        types[1] = IModule.ModuleType.TRACKER;
    }

}
