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

pragma solidity 0.8.30;

import { IdentityFactory } from "@onchain-id/solidity/contracts/factory/IdentityFactory.sol";
import { ERC734Validator } from "@onchain-id/solidity/contracts/modules/validators/ERC734Validator.sol";
import { ReputationRegistry } from "@onchain-id/solidity/contracts/reputation/ReputationRegistry.sol";
import { ERC1967Proxy } from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/// @notice Deploys the ONCHAINID singletons the way ONCHAINID 3.1 ships them: the implementation, then
///         an ERC-1967 proxy that calls `initialize` in the same transaction. Internal library
///         functions are inlined, so both are created by the calling test contract.
///
/// @dev Mirrors `IdentityHelper` in ONCHAINID's own tests, which cannot be imported here because its
///      root-relative `contracts/...` imports would resolve against this repository. Keep it in sync
///      when the ONCHAINID pin moves.
library OnchainIdProxyDeployer {

    /// @dev Deploys an IdentityFactory governed by `authority`. Its beacon is created later, by
    ///      `initializeBeacon`.
    function deployIdentityFactory(address authority) internal returns (IdentityFactory) {
        IdentityFactory implementation = new IdentityFactory();
        bytes memory initCall = abi.encodeCall(IdentityFactory.initialize, (authority));
        return IdentityFactory(address(new ERC1967Proxy(address(implementation), initCall)));
    }

    /// @dev Deploys the ReputationRegistry that scores the identities of `identityFactory`.
    function deployReputationRegistry(address authority, address identityFactory)
        internal
        returns (ReputationRegistry)
    {
        ReputationRegistry implementation = new ReputationRegistry();
        bytes memory initCall = abi.encodeCall(ReputationRegistry.initialize, (authority, identityFactory));
        return ReputationRegistry(address(new ERC1967Proxy(address(implementation), initCall)));
    }

    /// @dev Deploys the ERC734Validator every identity of `identityFactory` keeps its keys and claims in.
    function deployERC734Validator(address authority, address identityFactory, address reputationRegistry)
        internal
        returns (ERC734Validator)
    {
        ERC734Validator implementation = new ERC734Validator();
        bytes memory initCall =
            abi.encodeCall(ERC734Validator.initialize, (authority, identityFactory, reputationRegistry));
        return ERC734Validator(address(new ERC1967Proxy(address(implementation), initCall)));
    }

}
