// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {Test} from "forge-std/Test.sol";
import {SyntraFeeVault} from "../src/config/SyntraFeeVault.sol";
import {MockERC20} from "./utils/MockERC20.sol";

contract SyntraFeeVaultTest is Test {
    SyntraFeeVault vault;
    MockERC20 token;
    address constant OWNER = address(0xA11CE);
    address constant OPERATOR = address(0xB0B);
    address constant TREASURY = address(0xCAFE);

    function setUp() public {
        vault = new SyntraFeeVault(OWNER);
        token = new MockERC20("Mock", "MOCK", 18);
        token.mint(address(vault), 0);
        vm.prank(OWNER);
        vault.setOperator(OPERATOR, true);
    }

    function testNotifyAndWithdraw() public {
        token.mint(address(vault), 1_000 ether);

        vm.prank(OPERATOR);
        vault.notifyFeeReceived(address(token), 1_000 ether);
        assertEq(vault.accruedByToken(address(token)), 1_000 ether);

        vm.prank(OWNER);
        vault.withdraw(address(token), TREASURY, 400 ether);
        assertEq(vault.accruedByToken(address(token)), 600 ether);
        assertEq(token.balanceOf(TREASURY), 400 ether);
    }

    function testSyncAccounting() public {
        vm.prank(OWNER);
        vault.syncAccounting(address(token), 123);
        assertEq(vault.accruedByToken(address(token)), 123);
    }
}
