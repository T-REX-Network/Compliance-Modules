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
import { RolesLib } from "@trex/contracts/libraries/RolesLib.sol";
import { Token } from "@trex/contracts/token/Token.sol";
import { ICheckpointModule } from "contracts/interfaces/ICheckpointModule.sol";
import { CheckpointModule } from "contracts/modules/CheckpointModule.sol";

import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";
import { IAccessManaged } from "@openzeppelin/contracts/access/manager/IAccessManaged.sol";
import { IERC165 } from "@openzeppelin/contracts/utils/introspection/IERC165.sol";

import { ModuleSuiteTest } from "test/helpers/ModuleSuiteTest.sol";

contract CheckpointModuleTest is ModuleSuiteTest {

    uint64 internal checkpointRole = RolesLib.forDomain(DOMAIN, "CHECKPOINT_TAKER");
    address internal payer = makeAddr("payer");
    CheckpointModule internal checkpointModule;

    function setUp() public override {
        super.setUp();
        checkpointModule = CheckpointModule(module);
        _mint(alice, 100);
        _mint(bob, 50);
        _bindModule();
        _setCheckpointRole(address(boundCompliance));
        accessManager.grantRole(checkpointRole, payer, NO_EXECUTION_DELAY);
    }

    // ==== takeCheckpoint Tests ====

    function test_takeCheckpoint_Success_WhenTheTokenAlreadyCirculates() public {
        assertEq(checkpointModule.latestCheckpointOf(address(boundCompliance)), 0);
        vm.expectEmit(module);
        emit ICheckpointModule.CheckpointTaken(address(boundCompliance), 1, 150);

        uint256 checkpointId = _takeCheckpoint();

        assertEq(checkpointId, 1);
        assertEq(checkpointModule.latestCheckpointOf(address(boundCompliance)), 1);
        (uint256 takenAt, uint256 totalSupply) = checkpointModule.checkpointOf(address(boundCompliance), checkpointId);
        assertEq(takenAt, block.timestamp);
        assertEq(totalSupply, 150);
        _assertPositionsAt(checkpointId, 100, 50, 0);
    }

    /// @notice Owning the compliance is not enough: the role is separate from the one that changes the rules.
    function test_takeCheckpoint_RevertWhen_TheCallerHasNoCheckpointRole() public {
        _expectCheckpointRefused(deployer);
        _expectCheckpointRefused(another);
    }

    function test_takeCheckpoint_RevertWhen_TheOwnerGoesThroughTheCompliance() public {
        vm.prank(deployer);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessManaged.AccessManagedUnauthorized.selector, address(boundCompliance))
        );
        boundCompliance.callModuleFunction(
            abi.encodeCall(ICheckpointModule.takeCheckpoint, (address(boundCompliance))), module
        );
    }

    function test_takeCheckpoint_RevertWhen_TheRoleIsRevoked() public {
        _takeCheckpoint();
        accessManager.revokeRole(checkpointRole, payer);
        _expectCheckpointRefused(payer);
    }

    function test_takeCheckpoint_RevertWhen_TheRoleHasAnExecutionDelay() public {
        accessManager.grantRole(checkpointRole, another, 1 days);
        _expectCheckpointRefused(another);
    }

    /// @notice The module is shared: the payer of one token must not take checkpoints of another.
    function test_takeCheckpoint_RevertWhen_TheRoleIsForAnotherToken() public {
        Token otherToken = _deployTokenWithModule(new bytes[](0));
        address otherCompliance = address(otherToken.compliance());

        vm.prank(payer);
        vm.expectRevert(abi.encodeWithSelector(IAccessManaged.AccessManagedUnauthorized.selector, payer));
        checkpointModule.takeCheckpoint(otherCompliance);
    }

    function test_takeCheckpoint_RevertWhen_TheComplianceIsNotBound() public {
        _removeModule();
        vm.prank(payer);
        vm.expectRevert(ErrorsLib.ComplianceNotBound.selector);
        checkpointModule.takeCheckpoint(address(boundCompliance));
    }

    function test_takeCheckpoint_RevertWhen_TheModuleWasForceRemoved() public {
        _forceRemoveModule();
        vm.prank(payer);
        vm.expectRevert(_notTracking());
        checkpointModule.takeCheckpoint(address(boundCompliance));
    }

    function test_supportsInterface_Success_WhenAPayerLooksForCheckpoints() public view {
        assertTrue(IERC165(module).supportsInterface(type(ICheckpointModule).interfaceId));
    }

    // ==== Every movement after a checkpoint ====

    function test_transfer_Success_WhenTheCheckpointKeepsTheOldPositions() public {
        uint256 checkpointId = _takeCheckpoint();

        _transfer(alice, charlie, 100);
        _transfer(charlie, bob, 30);

        _assertPositionsAt(checkpointId, 100, 50, 0);
    }

    function test_mintAndBurn_Success_WhenTheCheckpointKeepsTheOldSupply() public {
        uint256 checkpointId = _takeCheckpoint();

        _mint(alice, 7);
        _mint(charlie, 9);
        _burn(bob, 50);

        _assertPositionsAt(checkpointId, 100, 50, 0);
        (, uint256 totalSupply) = checkpointModule.checkpointOf(address(boundCompliance), checkpointId);
        assertEq(totalSupply, 150);
    }

    function test_forcedTransfer_Success_WhenTheCheckpointKeepsTheOldPositions() public {
        uint256 checkpointId = _takeCheckpoint();

        _forceTransfer(alice, charlie, 40);

        _assertPositionsAt(checkpointId, 100, 50, 0);
    }

    /// @notice The investor is paid, not the wallet: the position is the same before and after a recovery.
    function test_recoveryAddress_Success_WhenTheInvestorKeepsTheirEntitlement() public {
        uint256 checkpointId = _takeCheckpoint();

        vm.prank(agent);
        token.recoveryAddress(alice, makeAddr("aliceNew"), address(aliceIdentity));
        _transfer(makeAddr("aliceNew"), bob, 100);

        _assertPositionsAt(checkpointId, 100, 50, 0);
    }

    function test_transfer_Success_WhenARelocationChangesNothing() public {
        uint256 checkpointId = _takeCheckpoint();
        address aliceSecond = _registerSecondWallet(aliceIdentity, "aliceSecond");

        _transfer(alice, aliceSecond, 60);
        _assertPositionsAt(checkpointId, 100, 50, 0);

        _transfer(aliceSecond, bob, 60);
        _assertPositionsAt(checkpointId, 100, 50, 0);
    }

    function test_afterTransfer_Success_WhenAnUnknownKindIsRecorded() public {
        uint256 checkpointId = _takeCheckpoint();
        // The ledger holds the positions after the movement: Alice had 5 more, Bob 5 less.
        vm.prank(address(boundCompliance));
        checkpointModule.afterTransfer(_context(aliceIdentity, bobIdentity, 5, UNKNOWN_KIND));

        _assertPositionsAt(checkpointId, 105, 45, 0);
    }

    function test_afterTransfer_RevertWhen_CalledDirectly() public {
        vm.expectRevert(ErrorsLib.OnlyBoundComplianceCanCall.selector);
        checkpointModule.afterTransfer(_context(aliceIdentity, bobIdentity, 1, MovementKindLib.TRANSFER));
    }

    // ==== Several checkpoints ====

    function test_positionAt_Success_WhenNothingMovedBetweenTwoCheckpoints() public {
        uint256 first = _takeCheckpoint();
        uint256 second = _takeCheckpoint();
        _transfer(alice, bob, 100);
        uint256 third = _takeCheckpoint();
        _transfer(bob, charlie, 150);

        _assertPositionsAt(first, 100, 50, 0);
        _assertPositionsAt(second, 100, 50, 0);
        _assertPositionsAt(third, 0, 150, 0);
    }

    // ==== Cross-chain Tests ====

    /// @notice Tokens on a satellite count for their owner, and count for the sender until the settlement lands.
    function test_handleSettlement_Success_WhenACheckpointIsTakenInFlight() public {
        _fundAliceSatellite(80);
        uint256 validationId = _issueAliceToBob(1, 80);
        uint256 inFlight = _takeCheckpoint();

        _settleAliceToBob(validationId, 80);
        uint256 settled = _takeCheckpoint();

        _assertPositionsAt(inFlight, 180, 50, 0);
        _assertPositionsAt(settled, 100, 130, 0);
    }

    // ==== Unreadable checkpoints ====

    function test_positionAt_RevertWhen_TheCheckpointWasNeverTaken() public {
        _takeCheckpoint();
        _expectUnknownCheckpoint(0);
        _expectUnknownCheckpoint(2);
    }

    function test_positionAt_RevertWhen_TheModuleWasRemoved() public {
        uint256 checkpointId = _takeCheckpoint();
        _removeModule();
        _expectUnknownCheckpoint(checkpointId);
    }

    /// @notice Movements were missed while it was removed: the old checkpoint stays closed and its number is not
    ///         given to the next one.
    function test_positionAt_RevertWhen_TheCheckpointIsFromAnEarlierBinding() public {
        uint256 beforeRemoval = _takeCheckpoint();
        _removeModule();
        _transfer(alice, bob, 100);
        _bindModule();

        uint256 afterRemoval = _takeCheckpoint();

        assertEq(afterRemoval, beforeRemoval + 1);
        _expectUnknownCheckpoint(beforeRemoval);
        _assertPositionsAt(afterRemoval, 0, 150, 0);
    }

    /// @notice A forced removal never tells the module, which would otherwise answer from positions it stopped
    ///         following.
    function test_positionAt_RevertWhen_TheModuleWasForceRemoved() public {
        uint256 checkpointId = _takeCheckpoint();
        _forceRemoveModule();
        _transfer(alice, bob, 100);

        vm.expectRevert(_notTracking());
        checkpointModule.positionAt(address(boundCompliance), address(aliceIdentity), checkpointId);
    }

    // ==== positionAtTimestamp Tests ====

    function test_positionAtTimestamp_Success_WhenNoCheckpointWasTaken() public {
        uint256 start = _nextBlock();
        _transfer(alice, bob, 10);
        uint256 middle = _nextBlock();
        _transfer(bob, charlie, 60);
        uint256 last = _nextBlock();
        _nextBlock();

        _assertPositionsAtTimestamp(start, 90, 60, 0);
        _assertPositionsAtTimestamp(middle - 1, 90, 60, 0);
        _assertPositionsAtTimestamp(middle, 90, 0, 60);
        _assertPositionsAtTimestamp(last, 90, 0, 60);
    }

    /// @notice A timestamp means the end of its block, whatever happened inside it.
    function test_positionAtTimestamp_Success_WhenSeveralMovementsShareABlock() public {
        uint256 before = _nextBlock();
        _takeCheckpoint();
        uint256 busy = _nextBlock();
        _transfer(alice, bob, 100);
        _transfer(bob, charlie, 120);
        _transfer(charlie, alice, 5);
        _nextBlock();

        _assertPositionsAtTimestamp(before, 100, 50, 0);
        _assertPositionsAtTimestamp(busy, 5, 30, 115);
    }

    /// @notice A checkpoint is exact inside its block, the timestamp of the same block is not.
    function test_positionAtTimestamp_Success_WhenTokensMoveAfterACheckpointInTheSameBlock() public {
        uint256 recordDate = _nextBlock();
        uint256 checkpointId = _takeCheckpoint();
        _transfer(alice, bob, 100);
        _nextBlock();

        _assertPositionsAt(checkpointId, 100, 50, 0);
        _assertPositionsAtTimestamp(recordDate, 0, 150, 0);
    }

    function test_positionAtTimestamp_Success_WhenMintedBurnedForcedAndRecovered() public {
        uint256 start = _nextBlock();
        _mint(charlie, 9);
        uint256 burned = _nextBlock();
        _burn(bob, 50);
        uint256 forced = _nextBlock();
        _forceTransfer(alice, charlie, 40);
        uint256 recovered = _nextBlock();
        vm.prank(agent);
        token.recoveryAddress(alice, makeAddr("aliceNew"), address(aliceIdentity));
        _nextBlock();

        _assertPositionsAtTimestamp(start, 100, 50, 9);
        _assertPositionsAtTimestamp(burned, 100, 0, 9);
        _assertPositionsAtTimestamp(forced, 60, 0, 49);
        _assertPositionsAtTimestamp(recovered, 60, 0, 49);
    }

    /// @notice In flight, the tokens still count for the sender.
    function test_positionAtTimestamp_Success_WhenAMovementSettlesFromAnotherChain() public {
        _nextBlock();
        _fundAliceSatellite(80);
        uint256 validationId = _issueAliceToBob(1, 80);
        uint256 inFlight = block.timestamp;
        uint256 settled = _nextBlock();
        _settleAliceToBob(validationId, 80);
        _nextBlock();

        _assertPositionsAtTimestamp(inFlight, 180, 50, 0);
        _assertPositionsAtTimestamp(settled, 100, 130, 0);
    }

    function test_positionAtTimestamp_RevertWhen_TheTimestampIsNotOver() public {
        _takeCheckpoint();
        _expectTimestampNotPast(block.timestamp);
        _expectTimestampNotPast(type(uint256).max);
    }

    function test_positionAtTimestamp_RevertWhen_TheTimestampIsBeforeTheHistory() public {
        uint256 beforeAnything = _nextBlock();
        _nextBlock();
        assertEq(checkpointModule.historyStartOf(address(boundCompliance)), 0);
        _expectBeforeHistory(beforeAnything, 0);

        _transfer(alice, bob, 1);
        uint256 historyStart = block.timestamp;
        _nextBlock();
        _transfer(alice, bob, 1);

        assertEq(checkpointModule.historyStartOf(address(boundCompliance)), historyStart);
        _expectBeforeHistory(historyStart - 1, historyStart);
        _assertPositionsAtTimestamp(historyStart, 99, 51, 0);
    }

    /// @notice Movements were missed while it was removed: what came before the new binding cannot be read.
    function test_positionAtTimestamp_RevertWhen_TheTimestampIsFromAnEarlierBinding() public {
        uint256 beforeRemoval = _nextBlock();
        _takeCheckpoint();
        _nextBlock();
        _removeModule();
        _transfer(alice, bob, 100);
        _bindModule();
        _takeCheckpoint();
        uint256 newStart = block.timestamp;
        _nextBlock();

        _expectBeforeHistory(beforeRemoval, newStart);
        _assertPositionsAtTimestamp(newStart, 0, 150, 0);
    }

    function test_positionAtTimestamp_RevertWhen_TheModuleWasForceRemoved() public {
        uint256 timestamp = _nextBlock();
        _takeCheckpoint();
        _nextBlock();
        _forceRemoveModule();

        _expectTimestampRefused(timestamp, _notTracking());
    }

    // ==== totalSupplyAtTimestamp Tests ====

    /// @notice Every movement of a block counts, those after a checkpoint of the same block included.
    function test_totalSupplyAtTimestamp_Success_WhenMintedAfterACheckpointInTheSameBlock() public {
        uint256 recordDate = _nextBlock();
        uint256 checkpointId = _takeCheckpoint();
        _mint(charlie, 50);
        _burn(bob, 20);
        _nextBlock();
        _mint(alice, 775);

        (, uint256 supplyAtCheckpoint) = checkpointModule.checkpointOf(address(boundCompliance), checkpointId);
        assertEq(supplyAtCheckpoint, 150);
        assertEq(_supplyAtTimestamp(recordDate), 180);
    }

    function test_totalSupplyAtTimestamp_Success_WhenReadOneSecondBeforeABurn() public {
        _takeCheckpoint();
        uint256 burnedAt = _nextBlock();
        _burn(bob, 50);
        _nextBlock();

        assertEq(_supplyAtTimestamp(burnedAt - 1), 150);
        assertEq(_supplyAtTimestamp(burnedAt), 100);
    }

    /// @notice The burn between the two bindings was missed: the new history starts from the supply it finds.
    function test_totalSupplyAtTimestamp_Success_WhenMintedAfterASecondBinding() public {
        _mint(alice, 1);
        _nextBlock();
        _removeModule();
        _burn(bob, 50);
        _bindModule();
        _takeCheckpoint();
        uint256 newStart = block.timestamp;
        uint256 mintedAt = _nextBlock();
        _mint(charlie, 9);
        _nextBlock();

        assertEq(_supplyAtTimestamp(newStart), 101);
        assertEq(_supplyAtTimestamp(mintedAt), 110);
    }

    /// @notice A wallet with no identity moves tokens, not the supply: only the zero wallet is a mint or a burn.
    function test_totalSupplyAtTimestamp_Success_WhenAWalletHasNoIdentity() public {
        IIdentity noIdentity = IIdentity(address(0));
        IModule.TransferContext memory fromStranger = _context(noIdentity, aliceIdentity, 10, MovementKindLib.TRANSFER);
        fromStranger.fromWallet = bytes32(uint256(3));
        IModule.TransferContext memory toStranger = _context(aliceIdentity, noIdentity, 10, MovementKindLib.TRANSFER);
        toStranger.toWallet = bytes32(uint256(3));
        _takeCheckpoint();
        uint256 start = block.timestamp;

        uint256 middle = _nextBlock();
        vm.startPrank(address(boundCompliance));
        checkpointModule.afterTransfer(fromStranger);
        _nextBlock();
        checkpointModule.afterTransfer(toStranger);
        vm.stopPrank();
        _nextBlock();

        assertEq(_supplyAtTimestamp(start), 150, "before the first");
        assertEq(_supplyAtTimestamp(middle), 150, "before the second");
    }

    function test_supplyAndPositions_Success_WhenACouponIsPaidFromATimestamp() public {
        uint256 couponAmount = 1_000_000;
        uint256 recordDate = _nextBlock();
        _takeCheckpoint();
        _mint(charlie, 50);
        _nextBlock();
        _mint(alice, 775);
        _transfer(bob, charlie, 50);

        uint256[] memory positions =
            checkpointModule.positionsAtTimestamp(address(boundCompliance), _identities(), recordDate);
        uint256 supply = _supplyAtTimestamp(recordDate);

        assertEq(couponAmount * positions[0] / supply, 500_000, "alice held 100 of 200");
        assertEq(couponAmount * positions[1] / supply, 250_000, "bob held 50 of 200");
        assertEq(couponAmount * positions[2] / supply, 250_000, "charlie held 50 of 200");
    }

    // ==== The history against a model ====

    /// @notice Random movements, some sharing a block: every past block still reads what the ledger said at its end.
    function testFuzz_positionAtTimestamp_MatchesTheLedgerAtEachBlock(uint256[12] memory seeds) public {
        uint256[] memory timestamps = new uint256[](seeds.length);
        uint256[3][] memory expected = new uint256[3][](seeds.length);
        _takeCheckpoint();
        for (uint256 i = 0; i < seeds.length; i++) {
            _moveAtRandom(seeds[i] >> 8);
            bool sharesTheNextBlock = seeds[i] % 3 == 0;
            timestamps[i] = block.timestamp;
            expected[i] = _ledgerPositions();
            if (!sharesTheNextBlock) _nextBlock();
        }
        _nextBlock();

        for (uint256 i = 0; i < seeds.length; i++) {
            bool isLastOfItsBlock = i + 1 == seeds.length || timestamps[i + 1] != timestamps[i];
            if (!isLastOfItsBlock) continue;
            _assertPositionsAtTimestamp(timestamps[i], expected[i][0], expected[i][1], expected[i][2]);
        }
    }

    /// @notice Random movements with a checkpoint between them: every checkpoint still reads what the ledger said
    ///         when it was taken, and the positions add up to its supply.
    function testFuzz_positionsAt_MatchTheLedgerAtEachCheckpoint(uint256[12] memory seeds) public {
        uint256[3][] memory expected = new uint256[3][](seeds.length + 1);
        for (uint256 i = 0; i < seeds.length; i++) {
            bool takesCheckpoint = seeds[i] % 2 == 0;
            if (takesCheckpoint) expected[_takeCheckpoint()] = _ledgerPositions();
            _moveAtRandom(seeds[i] >> 8);
        }

        uint256 latest = checkpointModule.latestCheckpointOf(address(boundCompliance));
        for (uint256 id = 1; id <= latest; id++) {
            _assertPositionsAt(id, expected[id][0], expected[id][1], expected[id][2]);
            (, uint256 totalSupply) = checkpointModule.checkpointOf(address(boundCompliance), id);
            assertEq(expected[id][0] + expected[id][1] + expected[id][2], totalSupply, "sum of positions");
        }
    }

    // ==== Helpers ====

    function _takeCheckpoint() private returns (uint256) {
        vm.prank(payer);
        return checkpointModule.takeCheckpoint(address(boundCompliance));
    }

    function _setCheckpointRole(address compliance) private {
        bytes4[] memory selectors = new bytes4[](1);
        selectors[0] = ICheckpointModule.takeCheckpoint.selector;
        accessManager.setTargetFunctionRole(compliance, selectors, checkpointRole);
    }

    function _forceRemoveModule() private {
        vm.prank(deployer);
        boundCompliance.forceRemoveModule(module);
    }

    /// @dev Moves to a later block and returns its timestamp.
    function _nextBlock() private returns (uint256) {
        skip(12);
        return block.timestamp;
    }

    function _notTracking() private view returns (bytes memory) {
        return abi.encodeWithSelector(ICheckpointModule.CheckpointModule_NotTracking.selector, address(boundCompliance));
    }

    function _expectCheckpointRefused(address caller) private {
        vm.prank(caller);
        vm.expectRevert(abi.encodeWithSelector(IAccessManaged.AccessManagedUnauthorized.selector, caller));
        checkpointModule.takeCheckpoint(address(boundCompliance));
    }

    function _supplyAtTimestamp(uint256 timestamp) private view returns (uint256) {
        return checkpointModule.totalSupplyAtTimestamp(address(boundCompliance), timestamp);
    }

    function _identities() private view returns (address[] memory identities) {
        identities = new address[](3);
        identities[0] = address(aliceIdentity);
        identities[1] = address(bobIdentity);
        identities[2] = address(charlieIdentity);
    }

    /// @dev The three reads by timestamp refuse the same way.
    function _expectTimestampRefused(uint256 timestamp, bytes memory reason) private {
        vm.expectRevert(reason);
        checkpointModule.positionAtTimestamp(address(boundCompliance), address(aliceIdentity), timestamp);
        vm.expectRevert(reason);
        checkpointModule.positionsAtTimestamp(address(boundCompliance), new address[](0), timestamp);
        vm.expectRevert(reason);
        checkpointModule.totalSupplyAtTimestamp(address(boundCompliance), timestamp);
    }

    function _expectTimestampNotPast(uint256 timestamp) private {
        _expectTimestampRefused(
            timestamp, abi.encodeWithSelector(ICheckpointModule.CheckpointModule_TimestampNotPast.selector, timestamp)
        );
    }

    function _expectBeforeHistory(uint256 timestamp, uint256 historyStart) private {
        _expectTimestampRefused(
            timestamp,
            abi.encodeWithSelector(
                ICheckpointModule.CheckpointModule_BeforeHistory.selector,
                address(boundCompliance),
                timestamp,
                historyStart
            )
        );
    }

    function _assertPositionsAtTimestamp(uint256 timestamp, uint256 ofAlice, uint256 ofBob, uint256 ofCharlie)
        private
        view
    {
        address compliance = address(boundCompliance);
        uint256[] memory positions = checkpointModule.positionsAtTimestamp(compliance, _identities(), timestamp);

        assertEq(positions[0], ofAlice, "alice");
        assertEq(positions[1], ofBob, "bob");
        assertEq(positions[2], ofCharlie, "charlie");
        uint256 aloneForAlice = checkpointModule.positionAtTimestamp(compliance, address(aliceIdentity), timestamp);
        assertEq(aloneForAlice, ofAlice, "read alone");
        assertEq(_supplyAtTimestamp(timestamp), ofAlice + ofBob + ofCharlie, "sum of positions");
    }

    function _moveAtRandom(uint256 seed) private {
        address[3] memory wallets = [alice, bob, charlie];
        address from = wallets[seed % 3];
        address to = wallets[(seed >> 8) % 3];
        uint256 amount = (seed >> 24) % (token.balanceOf(from) + 1);
        uint256 action = (seed >> 16) % 4;

        if (action == 0) _mint(to, (seed >> 24) % 1000);
        if (action == 1) _burn(from, amount);
        if (action == 2) _transfer(from, to, amount);
        if (action == 3) _forceTransfer(from, to, amount);
    }

    function _ledgerPositions() private view returns (uint256[3] memory) {
        return [_position(aliceIdentity), _position(bobIdentity), _position(charlieIdentity)];
    }

    function _assertPositionsAt(uint256 checkpointId, uint256 ofAlice, uint256 ofBob, uint256 ofCharlie) private view {
        uint256[] memory positions = checkpointModule.positionsAt(address(boundCompliance), _identities(), checkpointId);

        assertEq(positions[0], ofAlice, "alice");
        assertEq(positions[1], ofBob, "bob");
        assertEq(positions[2], ofCharlie, "charlie");
        uint256 aloneForAlice =
            checkpointModule.positionAt(address(boundCompliance), address(aliceIdentity), checkpointId);
        assertEq(aloneForAlice, ofAlice, "read alone");
    }

    /// @dev The three reads refuse the same way.
    function _expectUnknownCheckpoint(uint256 checkpointId) private {
        bytes memory unknownCheckpoint = abi.encodeWithSelector(
            ICheckpointModule.CheckpointModule_UnknownCheckpoint.selector, address(boundCompliance), checkpointId
        );
        vm.expectRevert(unknownCheckpoint);
        checkpointModule.positionAt(address(boundCompliance), address(aliceIdentity), checkpointId);
        vm.expectRevert(unknownCheckpoint);
        checkpointModule.positionsAt(address(boundCompliance), new address[](0), checkpointId);
        vm.expectRevert(unknownCheckpoint);
        checkpointModule.checkpointOf(address(boundCompliance), checkpointId);
    }

    // ==== Suite hooks ====

    function _newImplementation() internal override returns (address) {
        return address(new CheckpointModule());
    }

    function _expectedName() internal pure override returns (string memory) {
        return "CheckpointModule";
    }

    function _expectedTypes() internal pure override returns (IModule.ModuleType[] memory) {
        return _oneType(IModule.ModuleType.TRACKER);
    }

}
