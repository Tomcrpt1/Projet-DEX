// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {Test} from "forge-std/Test.sol";
import {SyntraFactory} from "../../src/factory/SyntraFactory.sol";
import {SyntraConfigRegistry} from "../../src/config/SyntraConfigRegistry.sol";
import {SyntraFeeVault} from "../../src/config/SyntraFeeVault.sol";
import {SyntraStablePool} from "../../src/pools/SyntraStablePool.sol";
import {SyntraLPToken} from "../../src/tokens/SyntraLPToken.sol";
import {MockERC20} from "../utils/MockERC20.sol";

contract SyntraStablePoolTest is Test {
    SyntraFactory internal factory;
    SyntraConfigRegistry internal registry;
    SyntraFeeVault internal feeVault;
    MockERC20 internal usdc;
    MockERC20 internal usdt;
    SyntraStablePool internal pool;
    SyntraLPToken internal lpToken;

    address internal owner = address(this);
    address internal router = address(0x5678);

    function setUp() external {
        SyntraConfigRegistry.FeeConfig memory feeConfig = SyntraConfigRegistry.FeeConfig({
            swapFeeBps: 30,
            protocolShareBps: 5,
            feeRecipient: address(0xBEEF)
        });
        registry = new SyntraConfigRegistry(owner, feeConfig, 10_000_000 ether);
        feeVault = new SyntraFeeVault(owner);

        factory = new SyntraFactory(owner, router, address(registry), address(feeVault));
        factory.setOperator(address(this), true);

        usdc = new MockERC20("USD Coin", "USDC", 6);
        usdt = new MockERC20("Tether", "USDT", 6);

        factory.setTokenWhitelist(address(usdc), true);
        factory.setTokenWhitelist(address(usdt), true);

        address poolAddr = factory.createPool(address(usdc), address(usdt), true, 5_000); // A=50
        pool = SyntraStablePool(poolAddr);
        lpToken = pool.lpTokenContract();

        vm.prank(owner);
        feeVault.setOperator(poolAddr, true);
    }

    function _seedInitialLiquidity(uint256 amount) internal {
        usdc.mint(address(this), amount);
        usdt.mint(address(this), amount);

        usdc.transfer(address(pool), amount);
        usdt.transfer(address(pool), amount);
        pool.mint(address(this));
    }

    function testMintAndBurnStableLiquidity() external {
        _seedInitialLiquidity(1_000_000e6);
        assertGt(lpToken.balanceOf(address(this)), 0);

        uint256 liquidity = lpToken.balanceOf(address(this));
        lpToken.transfer(address(pool), liquidity);
        (uint256 amount0, uint256 amount1) = pool.burn(address(this));
        assertGt(amount0, 0);
        assertGt(amount1, 0);
    }

    function testStableSwapProducesExpectedOutput() external {
        _seedInitialLiquidity(5_000_000e6);

        usdc.mint(address(0xCAFE), 1_000_000e6);
        vm.prank(address(0xCAFE));
        usdc.transfer(address(pool), 500_000e6);

        vm.prank(address(0xCAFE));
        pool.swap(0, 470_000e6, address(0xCAFE), "");

        assertGt(feeVault.accruedByToken(address(usdc)), 0);
    }

    function testGetAmountOutAndInStable() external {
        _seedInitialLiquidity(5_000_000e6);
        uint256 quoteOut = pool.getAmountOut(100_000e6, address(usdc));
        assertGt(quoteOut, 0);

        uint256 requiredIn = pool.getAmountIn(quoteOut, address(usdt));
        assertGe(requiredIn, 100_000e6 - 1000);
    }

    function testBlocklistPreventsStableSwap() external {
        _seedInitialLiquidity(2_000_000e6);

        vm.prank(owner);
        registry.setBlocklisted(address(0xBAD), true);

        vm.prank(address(0xBAD));
        vm.expectRevert(SyntraStablePool.SyntraStablePool__BlockedAddress.selector);
        pool.swap(0, 10_000e6, address(0xBAD), "");
    }
}
