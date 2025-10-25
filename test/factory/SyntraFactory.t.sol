// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {Test} from "forge-std/Test.sol";
import {SyntraFactory} from "../../src/factory/SyntraFactory.sol";
import {SyntraConfigRegistry} from "../../src/config/SyntraConfigRegistry.sol";
import {SyntraFeeVault} from "../../src/config/SyntraFeeVault.sol";
import {SyntraVolatilePool} from "../../src/pools/SyntraVolatilePool.sol";
import {SyntraStablePool} from "../../src/pools/SyntraStablePool.sol";
import {MockERC20} from "../utils/MockERC20.sol";
import {AccessControlled} from "../../src/utils/AccessControlled.sol";

contract SyntraFactoryTest is Test {
    SyntraFactory internal factory;
    SyntraConfigRegistry internal registry;
    SyntraFeeVault internal feeVault;
    MockERC20 internal tokenA;
    MockERC20 internal tokenB;

    address internal owner = address(this);
    address internal router = address(0x1234);

    function setUp() external {
        SyntraConfigRegistry.FeeConfig memory feeConfig = SyntraConfigRegistry.FeeConfig({
            swapFeeBps: 30,
            protocolShareBps: 5,
            feeRecipient: address(0xBEEF)
        });
        registry = new SyntraConfigRegistry(owner, feeConfig, 10_000_000 ether);
        feeVault = new SyntraFeeVault(owner);

        factory = new SyntraFactory(owner, router, address(registry), address(feeVault));
        tokenA = new MockERC20("TokenA", "TKA", 18);
        tokenB = new MockERC20("TokenB", "TKB", 18);

        factory.setTokenWhitelist(address(tokenA), true);
        factory.setTokenWhitelist(address(tokenB), true);
    }

    function testCreatePoolStoresMetadata() external {
        address poolAddr = factory.createPool(address(tokenA), address(tokenB), false, 0);
        assertEq(factory.allPoolsLength(), 1);
        assertEq(factory.getPool(address(tokenA), address(tokenB), false), poolAddr);
        assertEq(factory.getPool(address(tokenB), address(tokenA), false), poolAddr);

        SyntraVolatilePool pool = SyntraVolatilePool(poolAddr);
        (uint112 reserve0, uint112 reserve1,) = pool.getReserves();
        assertEq(reserve0, 0);
        assertEq(reserve1, 0);
    }

    function testCreatePoolRevertsWhenDuplicate() external {
        factory.createPool(address(tokenA), address(tokenB), false, 0);
        vm.expectRevert(SyntraFactory.SyntraFactory__PoolExists.selector);
        factory.createPool(address(tokenB), address(tokenA), false, 0);
    }

    function testCreateStablePool() external {
        address poolAddr = factory.createPool(address(tokenA), address(tokenB), true, 5_000);
        assertEq(factory.getPool(address(tokenA), address(tokenB), true), poolAddr);
        SyntraStablePool pool = SyntraStablePool(poolAddr);
        (uint112 reserve0, uint112 reserve1,) = pool.getReserves();
        assertEq(reserve0, 0);
        assertEq(reserve1, 0);
    }

    function testStablePoolRequiresAmplification() external {
        vm.expectRevert(SyntraFactory.SyntraFactory__InvalidAmplification.selector);
        factory.createPool(address(tokenA), address(tokenB), true, 0);
    }

    function testCreatePoolRequiresWhitelist() external {
        MockERC20 tokenC = new MockERC20("TokenC", "TKC", 18);
        vm.expectRevert(SyntraFactory.SyntraFactory__TokenNotWhitelisted.selector);
        factory.createPool(address(tokenA), address(tokenC), false, 0);
    }

    function testUpdateConfigAndFeeVault() external {
        address newConfig = address(0xABCD);
        vm.expectRevert(AccessControlled.AccessControlled__ZeroAddress.selector);
        factory.setConfigRegistry(address(0));

        factory.setConfigRegistry(newConfig);
        assertEq(factory.configRegistry(), newConfig);

        address newFeeVault = address(0xCAFE);
        factory.setFeeVault(newFeeVault);
        assertEq(factory.feeVault(), newFeeVault);
    }
}
