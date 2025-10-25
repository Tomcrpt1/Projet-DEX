// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {Test} from "forge-std/Test.sol";
import {SyntraConfigRegistry} from "../src/config/SyntraConfigRegistry.sol";

contract SyntraConfigRegistryTest is Test {
    SyntraConfigRegistry registry;
    address constant OWNER = address(0xA11CE);
    address constant OPERATOR = address(0xB0B);
    address constant TREASURY = address(0x7);

    function setUp() public {
        SyntraConfigRegistry.FeeConfig memory feeConfig = SyntraConfigRegistry.FeeConfig({
            swapFeeBps: 30,
            protocolShareBps: 5,
            feeRecipient: TREASURY
        });
        registry = new SyntraConfigRegistry(OWNER, feeConfig, 10_000_000e18);
        vm.prank(OWNER);
        registry.setOperator(OPERATOR, true);
    }

    function testUpdateFees() public {
        SyntraConfigRegistry.FeeConfig memory beforeConfig = registry.feeConfig();
        assertEq(beforeConfig.swapFeeBps, 30);
        assertEq(beforeConfig.protocolShareBps, 5);
        assertEq(beforeConfig.feeRecipient, TREASURY);

        vm.prank(OWNER);
        registry.updateFees(35, 5, address(0x99));

        SyntraConfigRegistry.FeeConfig memory afterConfig = registry.feeConfig();
        assertEq(afterConfig.swapFeeBps, 35);
        assertEq(afterConfig.protocolShareBps, 5);
        assertEq(afterConfig.feeRecipient, address(0x99));
    }

    function testSetBoostWindows() public {
        SyntraConfigRegistry.BoostWindow[] memory windows = new SyntraConfigRegistry.BoostWindow[](2);
        windows[0] = SyntraConfigRegistry.BoostWindow({start: uint64(block.timestamp), end: uint64(block.timestamp + 14 days), multiplierBps: 20_000});
        windows[1] = SyntraConfigRegistry.BoostWindow({start: uint64(block.timestamp + 14 days), end: uint64(block.timestamp + 45 days), multiplierBps: 15_000});

        vm.prank(OWNER);
        registry.setBoostWindows(windows);

        SyntraConfigRegistry.BoostWindow[] memory stored = registry.getBoostWindows();
        assertEq(stored.length, 2);
        assertEq(stored[0].multiplierBps, 20_000);
        assertEq(stored[1].multiplierBps, 15_000);
    }

    function testBlocklistOperatorAccess() public {
        vm.prank(OPERATOR);
        registry.setBlocklisted(address(0x1234), true);
        assertTrue(registry.blocklisted(address(0x1234)));
    }

    function testGetPointBoostInfo() public {
        SyntraConfigRegistry.BoostWindow[] memory windows = new SyntraConfigRegistry.BoostWindow[](2);
        uint64 start = uint64(block.timestamp);
        windows[0] = SyntraConfigRegistry.BoostWindow({start: start, end: start + 14 days, multiplierBps: 20_000});
        windows[1] = SyntraConfigRegistry.BoostWindow({start: start + 14 days, end: start + 45 days, multiplierBps: 15_000});

        vm.prank(OWNER);
        registry.setBoostWindows(windows);
        vm.prank(OWNER);
        registry.setDecayConfig(start + 45 days, 300); // 3% weekly decay

        SyntraConfigRegistry.PointBoostInfo memory infoEarly = registry.getPointBoostInfo(start + 7 days);
        assertEq(infoEarly.activeMultiplierBps, 20_000);
        assertEq(infoEarly.weeksSinceDecayStart, 0);
        assertEq(infoEarly.weeklyDecayBps, 300);

        SyntraConfigRegistry.PointBoostInfo memory infoLate = registry.getPointBoostInfo(start + 53 days);
        assertEq(infoLate.activeMultiplierBps, 10_000);
        assertEq(infoLate.weeksSinceDecayStart, 1);
        assertEq(infoLate.weeklyDecayBps, 300);
    }
}
