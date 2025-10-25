// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {SyntraConfigRegistry} from "../src/config/SyntraConfigRegistry.sol";
import {SyntraFeeVault} from "../src/config/SyntraFeeVault.sol";

/// @notice Deployment helper for configuration contracts (registry + fee vault).
contract DeployConfigScript is Script {
    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address owner = vm.envAddress("MULTISIG_ADDRESS");
        address feeRecipient = vm.envAddress("TREASURY_ADDRESS");
        uint256 swapFeeBps = vm.envUint("SWAP_FEE_BPS");
        uint256 protocolShareBps = vm.envUint("PROTOCOL_SHARE_BPS");
        uint256 dailyEmission = vm.envUint("DAILY_EMISSION");

        SyntraConfigRegistry.FeeConfig memory feeConfig = SyntraConfigRegistry.FeeConfig({
            swapFeeBps: swapFeeBps,
            protocolShareBps: protocolShareBps,
            feeRecipient: feeRecipient
        });

        vm.startBroadcast(deployerKey);
        SyntraFeeVault feeVault = new SyntraFeeVault(owner);
        SyntraConfigRegistry registry = new SyntraConfigRegistry(owner, feeConfig, dailyEmission);
        vm.stopBroadcast();

        console2.log("SyntraFeeVault", address(feeVault));
        console2.log("SyntraConfigRegistry", address(registry));
    }
}
