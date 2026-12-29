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
import { LockupModule } from "contracts/modules/LockupModule.sol";

import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { ModuleSuiteTest } from "test/helpers/ModuleSuiteTest.sol";

contract LockupModuleTest is ModuleSuiteTest {

    uint256 internal constant POSITION = 1000;
    uint256 internal constant LOCKED = 700;
    uint256 internal constant FREE = POSITION - LOCKED;

    LockupModule internal lockupModule;
    uint256 internal releaseAt;

    function setUp() public override {
        super.setUp();
        lockupModule = LockupModule(module);
        releaseAt = block.timestamp + 365 days;
    }

    // ==== setLockup Tests ====

    function test_setLockup_Success_WhenCalledThroughTheCompliance() public {
        _bindModule();
        vm.expectEmit(module);
        emit LockupModule.LockupSet(address(boundCompliance), address(aliceIdentity), LOCKED, releaseAt);

        _callModule(_lockAlice(LOCKED));

        (uint256 amount, uint256 storedRelease) =
            lockupModule.lockupOf(address(boundCompliance), address(aliceIdentity));
        assertEq(amount, LOCKED);
        assertEq(storedRelease, releaseAt);
    }

    function test_setLockup_Success_WhenItReplacesTheCurrentLock() public {
        _bindModuleWith(_lockAlice(LOCKED));

        _callModule(_lockAlice(100));

        assertEq(lockupModule.lockedAmountOf(address(boundCompliance), address(aliceIdentity)), 100);
    }

    function test_setLockup_Success_WhenSeveralAreSetThroughMulticall() public {
        _bindModule();
        bytes[] memory calls = new bytes[](2);
        calls[0] = _lockAlice(LOCKED);
        calls[1] = abi.encodeCall(LockupModule.setLockup, (address(bobIdentity), 50, releaseAt));

        _callModule(abi.encodeWithSignature("multicall(bytes[])", calls));

        assertEq(lockupModule.lockedAmountOf(address(boundCompliance), address(aliceIdentity)), LOCKED);
        assertEq(lockupModule.lockedAmountOf(address(boundCompliance), address(bobIdentity)), 50);
    }

    function test_setLockup_RevertWhen_TheIdentityIsZero() public {
        _bindModule();
        vm.expectRevert(ErrorsLib.ZeroAddress.selector);
        _callModule(abi.encodeCall(LockupModule.setLockup, (address(0), LOCKED, releaseAt)));
    }

    function test_setLockup_RevertWhen_TheAmountIsZero() public {
        _bindModule();
        vm.expectRevert(LockupModule.LockupModule_ZeroAmount.selector);
        _callModule(_lockAlice(0));
    }

    function test_setLockup_RevertWhen_TheReleaseIsNotInTheFuture() public {
        _bindModule();
        releaseAt = block.timestamp;
        vm.expectRevert(
            abi.encodeWithSelector(LockupModule.LockupModule_ReleaseNotInTheFuture.selector, block.timestamp)
        );
        _callModule(_lockAlice(LOCKED));
    }

    function test_setLockup_RevertWhen_CalledDirectly() public {
        vm.prank(deployer);
        vm.expectRevert(ErrorsLib.OnlyBoundComplianceCanCall.selector);
        lockupModule.setLockup(address(aliceIdentity), LOCKED, releaseAt);
    }

    // ==== removeLockup Tests ====

    function test_removeLockup_Success_WhenTheTokensAreFreeAtOnce() public {
        _bindAndLockAlice();
        vm.expectEmit(module);
        emit LockupModule.LockupRemoved(address(boundCompliance), address(aliceIdentity));

        _callModule(abi.encodeCall(LockupModule.removeLockup, (address(aliceIdentity))));

        _transfer(alice, bob, POSITION);
        assertEq(token.balanceOf(bob), POSITION);
    }

    function test_removeLockup_RevertWhen_NothingIsLocked() public {
        _bindModule();
        vm.expectRevert(
            abi.encodeWithSelector(LockupModule.LockupModule_NothingLocked.selector, address(aliceIdentity))
        );
        _callModule(abi.encodeCall(LockupModule.removeLockup, (address(aliceIdentity))));
    }

    function test_removeLockup_RevertWhen_TheLockHasEnded() public {
        _bindAndLockAlice();
        vm.warp(releaseAt);
        vm.expectRevert(
            abi.encodeWithSelector(LockupModule.LockupModule_NothingLocked.selector, address(aliceIdentity))
        );
        _callModule(abi.encodeCall(LockupModule.removeLockup, (address(aliceIdentity))));
    }

    function test_removeLockup_RevertWhen_CalledDirectly() public {
        vm.prank(deployer);
        vm.expectRevert(ErrorsLib.OnlyBoundComplianceCanCall.selector);
        lockupModule.removeLockup(address(aliceIdentity));
    }

    function test_removeModule_Success_WhenTheLocksAreDiscarded() public {
        _bindAndLockAlice();
        _removeModule();
        _bindModule();

        _transfer(alice, bob, FREE + 1);
        assertEq(token.balanceOf(bob), FREE + 1);

        _callModule(_lockAlice(LOCKED));
        _expectTransferRefused(alice, bob, 1);
    }

    // ==== Transfer Tests ====

    function test_transfer_RevertWhen_ItReachesIntoTheLock() public {
        _bindAndLockAlice();

        _expectTransferRefused(alice, bob, FREE + 1);

        _transfer(alice, bob, FREE);
        _expectTransferRefused(alice, bob, 1);
    }

    function test_transfer_Success_WhenTheReleaseDateIsReached() public {
        _bindAndLockAlice();
        vm.warp(releaseAt - 1);
        _expectTransferRefused(alice, bob, POSITION);

        vm.warp(releaseAt);
        _transfer(alice, bob, POSITION);

        assertEq(token.balanceOf(bob), POSITION);
    }

    /// @notice The lock is on the investor: moving to another wallet is allowed and does not escape it.
    function test_transfer_RevertWhen_TheLockedTokensMovedToASecondWallet() public {
        _bindAndLockAlice();
        address aliceSecond = _registerSecondWallet(aliceIdentity, "aliceSecond");
        _transfer(alice, aliceSecond, POSITION);

        _expectTransferRefused(aliceSecond, bob, FREE + 1);

        _transfer(aliceSecond, bob, FREE);
    }

    function test_transfer_RevertWhen_MoreIsLockedThanOwned() public {
        _bindAndLockAlice();
        _callModule(_lockAlice(POSITION * 2));

        _expectTransferRefused(alice, bob, 1);
    }

    function test_transfer_Success_WhenTheRecipientIsTheOneLocked() public {
        _bindAndLockAlice();
        _mint(bob, 10);

        _transfer(bob, alice, 10);

        assertEq(token.balanceOf(alice), POSITION + 10);
    }

    // ==== What an agent may still do ====

    function test_agentMovements_Success_WhenTheTokensAreLocked() public {
        _bindAndLockAlice();
        _mint(alice, 5);
        _burn(alice, 5);
        _forceTransfer(alice, bob, FREE + 1);

        vm.prank(agent);
        token.recoveryAddress(alice, makeAddr("aliceNew"), address(aliceIdentity));

        assertEq(token.balanceOf(makeAddr("aliceNew")), LOCKED - 1);
        _expectTransferRefused(makeAddr("aliceNew"), bob, 1);
    }

    function test_allowedAmount_HasNoLimit_WhenTheMovementIsABurn() public {
        _bindAndLockAlice();
        IModule.TransferContext memory ctx =
            _context(aliceIdentity, IIdentity(address(0)), POSITION, MovementKindLib.BURN);
        assertEq(lockupModule.allowedAmount(ctx), NO_LIMIT);
    }

    function test_allowedAmount_IsTheFreeAmount_WhenTheKindIsUnknown() public {
        _bindAndLockAlice();
        assertEq(lockupModule.allowedAmount(_context(aliceIdentity, bobIdentity, 1, UNKNOWN_KIND)), FREE);
    }

    // ==== Cross-chain Tests ====

    function test_requestTransferValidation_Success_WhenNarrowedToWhatIsFree() public {
        _bindModuleWith(_lockAlice(LOCKED));
        _fundAliceSatellite(POSITION);

        uint256 first = _issueAliceToBob(1, 200);
        uint256 second = _issueAliceToBob(1, POSITION);

        assertEq(boundCompliance.validationOf(first).amountMax, 200);
        assertEq(boundCompliance.validationOf(second).amountMax, FREE - 200, "the first promise took its share");
        _expectIssuanceRefused(1, 1);
    }

    function testFuzz_allowedAmount_IsWhatIsNotLocked(uint256 position, uint256 locked) public {
        position = bound(position, 0, type(uint128).max);
        locked = bound(locked, 1, type(uint256).max);
        _mint(alice, position);
        _bindModuleWith(_lockAlice(locked));

        uint256 allowed = lockupModule.allowedAmount(_context(aliceIdentity, bobIdentity, 1, MovementKindLib.TRANSFER));

        uint256 free = position > locked ? position - locked : 0;
        assertEq(allowed, free);
    }

    // ==== Helpers ====

    function _lockAlice(uint256 amount) private view returns (bytes memory) {
        return abi.encodeCall(LockupModule.setLockup, (address(aliceIdentity), amount, releaseAt));
    }

    function _bindAndLockAlice() private {
        _mint(alice, POSITION);
        _bindModuleWith(_lockAlice(LOCKED));
    }

    // ==== Suite hooks ====

    function _newImplementation() internal override returns (address) {
        return address(new LockupModule());
    }

    function _expectedName() internal pure override returns (string memory) {
        return "LockupModule";
    }

    function _expectedTypes() internal pure override returns (IModule.ModuleType[] memory) {
        return _oneType(IModule.ModuleType.RULE);
    }

}
