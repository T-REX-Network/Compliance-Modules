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
import { IERC3643IdentityRegistry } from "@trex/contracts/ERC-3643/IERC3643IdentityRegistry.sol";
import { IComplianceLedger } from "@trex/contracts/compliance/modular/IComplianceLedger.sol";
import { IModularCompliance } from "@trex/contracts/compliance/modular/IModularCompliance.sol";
import { AbstractModuleUpgradeable } from "@trex/contracts/compliance/modular/modules/AbstractModuleUpgradeable.sol";
import { IModule } from "@trex/contracts/compliance/modular/modules/IModule.sol";
import { ModuleProxy } from "@trex/contracts/compliance/modular/modules/ModuleProxy.sol";
import { ITREXFactory } from "@trex/contracts/factory/ITREXFactory.sol";
import { ErrorsLib } from "@trex/contracts/libraries/ErrorsLib.sol";
import { Token } from "@trex/contracts/token/Token.sol";

import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";
import { IAccessManaged } from "@openzeppelin/contracts/access/manager/IAccessManaged.sol";
import { ERC1967Utils } from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Utils.sol";
import { SlotDerivation } from "@openzeppelin/contracts/utils/SlotDerivation.sol";
import { IERC165 } from "@openzeppelin/contracts/utils/introspection/IERC165.sol";

import { InteropSuiteTest } from "test/helpers/InteropSuiteTest.sol";
import { ERC7786GatewayMock } from "test/mocks/ERC7786GatewayMock.sol";

/// @dev The initializer every module has.
interface IModuleInitializer {

    function initialize(address accessManager) external;

}

/// @dev What the test of one module needs around it: a suite with a satellite chain open, the module behind its
///  proxy, and short names for the movements. The tests at the end hold for every module, so each file inherits them.
abstract contract ModuleSuiteTest is InteropSuiteTest {

    uint256 internal constant NO_LIMIT = type(uint256).max;
    /// @dev A movement kind no module was written for.
    uint8 internal constant UNKNOWN_KIND = 200;

    address internal module;
    bytes internal aliceSat;
    bytes internal bobSat;

    function setUp() public virtual override {
        super.setUp();
        _openEvmChain(token, POLYGON, address(_newTrustedGateway(POLYGON)));
        aliceSat = _linkSatelliteWallet(aliceIdentity, POLYGON, makeAccount("aliceOnPolygon"));
        bobSat = _linkSatelliteWallet(bobIdentity, POLYGON, makeAccount("bobOnPolygon"));
        module = _deployModule();

        vm.prank(agent);
        token.unpause();
    }

    // ==== What each test file says about its module ====

    function _newImplementation() internal virtual returns (address);

    function _expectedName() internal pure virtual returns (string memory);

    function _expectedTypes() internal pure virtual returns (IModule.ModuleType[] memory);

    // ==== Module helpers ====

    function _deployModule() internal returns (address) {
        return address(
            new ModuleProxy(
                _newImplementation(), abi.encodeCall(IModuleInitializer.initialize, (address(accessManager)))
            )
        );
    }

    function _bindModule() internal {
        vm.prank(deployer);
        boundCompliance.addModule(module);
    }

    function _bindModuleWith(bytes memory setting) internal {
        bytes[] memory settings = new bytes[](1);
        settings[0] = setting;
        vm.prank(deployer);
        boundCompliance.addAndSetModule(module, settings);
    }

    /// @dev A second token, ready to mint, whose module is bound by the factory instead of the owner.
    function _deployTokenWithModule(bytes[] memory settings) internal returns (Token newToken) {
        address[] memory modules = new address[](1);
        modules[0] = module;
        ITREXFactory.TokenDetails memory tokenDetails = ITREXFactory.TokenDetails({
            name: "Token With Module",
            symbol: "TWM",
            decimals: 0,
            irs: address(0),
            ONCHAINID: address(0),
            complianceModules: modules,
            complianceSettings: settings,
            accessManager: address(accessManager),
            accessManagerAdmin: address(0)
        });
        ITREXFactory.ClaimDetails memory noClaims = ITREXFactory.ClaimDetails({
            claimTopics: new uint256[](0), issuers: new address[](0), issuerClaims: new uint256[][](0)
        });

        _deploySuite("withModule", tokenDetails, noClaims);

        newToken = Token(trexFactory.getToken("withModule"));
        _setupTokenSuiteRoles(newToken);
        _registerIdentities(newToken);
        vm.prank(agent);
        newToken.unpause();
    }

    function _removeModule() internal {
        vm.prank(deployer);
        boundCompliance.removeModule(module);
    }

    /// @dev Calls the module as the compliance owner does.
    function _callModule(bytes memory callData) internal {
        vm.prank(deployer);
        boundCompliance.callModuleFunction(callData, module);
    }

    function _oneType(IModule.ModuleType moduleType) internal pure returns (IModule.ModuleType[] memory types) {
        types = new IModule.ModuleType[](1);
        types[0] = moduleType;
    }

    /// @dev A native movement as the compliance would describe it, for the kinds no token function produces.
    function _context(IIdentity from, IIdentity to, uint256 amount, uint8 kind)
        internal
        view
        returns (IModule.TransferContext memory ctx)
    {
        ctx.compliance = address(boundCompliance);
        ctx.fromIdentity = address(from);
        ctx.toIdentity = address(to);
        if (address(from) != address(0)) ctx.fromWallet = bytes32(uint256(1));
        if (address(to) != address(0)) ctx.toWallet = bytes32(uint256(2));
        ctx.amountMin = amount;
        ctx.amountMax = amount;
        ctx.kind = kind;
    }

    // ==== Movements ====

    function _mint(address to, uint256 amount) internal {
        vm.prank(agent);
        token.mint(to, amount);
    }

    function _burn(address from, uint256 amount) internal {
        vm.prank(agent);
        token.burn(from, amount);
    }

    function _transfer(address from, address to, uint256 amount) internal {
        vm.prank(from);
        token.transfer(to, amount);
    }

    function _forceTransfer(address from, address to, uint256 amount) internal {
        vm.prank(agent);
        token.forcedTransfer(from, to, amount);
    }

    function _expectMintRefused(address to, uint256 amount) internal {
        vm.prank(agent);
        vm.expectRevert(ERC3643ErrorsLib.ComplianceNotFollowed.selector);
        token.mint(to, amount);
    }

    function _expectTransferRefused(address from, address to, uint256 amount) internal {
        vm.prank(from);
        vm.expectRevert(ERC3643ErrorsLib.ComplianceNotFollowed.selector);
        token.transfer(to, amount);
    }

    /// @dev Alice asks to move from her satellite wallet to Bob's.
    function _issueAliceToBob(uint256 min, uint256 max) internal returns (uint256) {
        return _requestValidation(address(aliceIdentity), aliceSat, bobSat, min, max);
    }

    function _expectIssuanceRefused(uint256 min, uint256 max) internal {
        vm.prank(address(aliceIdentity));
        vm.expectRevert(abi.encodeWithSelector(ErrorsLib.EmptyValidationRange.selector, min, uint256(0)));
        boundCompliance.requestTransferValidation(aliceSat, bobSat, min, max, "");
    }

    function _settleAliceToBob(uint256 validationId, uint256 amount) internal {
        ERC7786GatewayMock gateway = ERC7786GatewayMock(token.routeFor(polygon));
        gateway.relay(_liteSettles(gateway, token, _settlement(validationId, aliceSat, bobSat, amount)));
    }

    function _discardAfterExpiry(uint256 validationId) internal {
        vm.warp(block.timestamp + VALIDITY_WINDOW + POLYGON_WINDOW + 1);
        uint256[] memory ids = new uint256[](1);
        ids[0] = validationId;
        vm.prank(keeper);
        boundCompliance.discardExpiredValidations(ids);
    }

    /// @dev Mints to Alice, who delegates the tokens to her satellite wallet: her position grows, her balance does not.
    function _fundAliceSatellite(uint256 amount) internal {
        _mint(alice, amount);
        vm.prank(alice);
        token.delegateOut(alice, aliceSat, amount);
    }

    function _registerSecondWallet(IIdentity identity, string memory label) internal returns (address wallet) {
        wallet = makeAddr(label);
        IERC3643IdentityRegistry identityRegistry = token.identityRegistry();
        vm.prank(agent);
        identityRegistry.registerIdentity(wallet, identity, 0);
    }

    function _position(IIdentity identity) internal view returns (uint256) {
        return IComplianceLedger(address(boundCompliance)).positionOf(address(identity));
    }

    // ==== Tests every module passes ====

    function test_declaration_Success_WhenReadFromTheProxy() public view {
        assertEq(IModule(module).name(), _expectedName(), "name");
        IModule.ModuleType[] memory types = IModule(module).moduleTypes();
        IModule.ModuleType[] memory expected = _expectedTypes();
        assertEq(types.length, expected.length, "number of types");
        for (uint256 i = 0; i < types.length; i++) {
            assertEq(uint8(types[i]), uint8(expected[i]), "type");
        }
        assertTrue(IModule(module).canComplianceBind(address(boundCompliance)), "binds to a token with no supply");
        assertTrue(IERC165(module).supportsInterface(type(IModule).interfaceId), "IModule");
        assertTrue(IERC165(module).supportsInterface(type(IERC165).interfaceId), "IERC165");
        assertFalse(IERC165(module).supportsInterface(0xffffffff), "the invalid interface id");
    }

    /// @notice No other test fails on a wrong slot constant, so it is compared with its formula here.
    function test_storageLocation_Success_WhenItIsTheERC7201Slot() public {
        bytes32 expectedSlot = SlotDerivation.erc7201Slot(string.concat("erc3643.storage.", _expectedName()));
        string memory expectedConstant = vm.replace(vm.toString(expectedSlot), "0x", "");

        assertTrue(vm.contains(vm.toString(_newImplementation().code), expectedConstant), "slot in the bytecode");
    }

    function test_deployTREXSuite_Success_WhenTheFactoryBindsTheModule() public {
        Token newToken = _deployTokenWithModule(new bytes[](0));

        assertTrue(IModularCompliance(address(newToken.compliance())).isModuleBound(module));
    }

    function test_initialize_RevertWhen_TheAccessManagerIsZero() public {
        address implementation = _newImplementation();
        vm.expectRevert(ErrorsLib.ZeroAddress.selector);
        new ModuleProxy(implementation, abi.encodeCall(IModuleInitializer.initialize, (address(0))));
    }

    function test_initialize_RevertWhen_CalledOnTheImplementation() public {
        IModuleInitializer implementation = IModuleInitializer(_newImplementation());
        vm.expectRevert(abi.encodeWithSignature("InvalidInitialization()"));
        implementation.initialize(address(accessManager));
    }

    function test_upgradeToAndCall_Success_WhenCalledByTheUpgradeRole() public {
        address newImplementation = _newImplementation();

        AbstractModuleUpgradeable(module).upgradeToAndCall(newImplementation, "");

        bytes32 storedImplementation = vm.load(module, ERC1967Utils.IMPLEMENTATION_SLOT);
        assertEq(address(uint160(uint256(storedImplementation))), newImplementation);
    }

    function test_upgradeToAndCall_RevertWhen_CallerHasNoRole() public {
        address newImplementation = _newImplementation();
        vm.prank(another);
        vm.expectRevert(abi.encodeWithSelector(IAccessManaged.AccessManagedUnauthorized.selector, another));
        AbstractModuleUpgradeable(module).upgradeToAndCall(newImplementation, "");
    }

}
