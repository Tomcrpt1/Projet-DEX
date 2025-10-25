// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {Test} from "forge-std/Test.sol";
import {SyntraFactory} from "../../src/factory/SyntraFactory.sol";
import {SyntraConfigRegistry} from "../../src/config/SyntraConfigRegistry.sol";
import {SyntraFeeVault} from "../../src/config/SyntraFeeVault.sol";
import {SyntraRouter} from "../../src/router/SyntraRouter.sol";
import {SyntraVolatilePool} from "../../src/pools/SyntraVolatilePool.sol";
import {SyntraLPToken} from "../../src/tokens/SyntraLPToken.sol";
import {MockERC20} from "../utils/MockERC20.sol";

contract SyntraRouterTest is Test {
    SyntraFactory internal factory;
    SyntraConfigRegistry internal registry;
    SyntraFeeVault internal feeVault;
    SyntraRouter internal router;

    MockERC20 internal weth;
    MockERC20 internal husd;
    MockERC20 internal usdc;
    MockERC20 internal usdt;

    address internal owner = address(this);
    address internal treasury = address(0xABCD);

    function setUp() external {
        SyntraConfigRegistry.FeeConfig memory feeConfig = SyntraConfigRegistry.FeeConfig({
            swapFeeBps: 30,
            protocolShareBps: 5,
            feeRecipient: treasury
        });
        registry = new SyntraConfigRegistry(owner, feeConfig, 10_000_000 ether);
        feeVault = new SyntraFeeVault(owner);

        factory = new SyntraFactory(owner, address(0x9999), address(registry), address(feeVault));
        factory.setOperator(address(this), true);

        weth = new MockERC20("Wrapped ETH", "WETH", 18);
        husd = new MockERC20("Hyper USD", "HUSD", 18);
        usdc = new MockERC20("USD Coin", "USDC", 6);
        usdt = new MockERC20("Tether", "USDT", 6);

        factory.setTokenWhitelist(address(weth), true);
        factory.setTokenWhitelist(address(husd), true);
        factory.setTokenWhitelist(address(usdc), true);
        factory.setTokenWhitelist(address(usdt), true);

        factory.createPool(address(weth), address(husd), false, 0);
        factory.createPool(address(usdc), address(usdt), true, 5_000);

        router = new SyntraRouter(address(factory), address(registry));

        vm.prank(owner);
        feeVault.setOperator(factory.getPool(address(weth), address(husd), false), true);
        vm.prank(owner);
        feeVault.setOperator(factory.getPool(address(usdc), address(usdt), true), true);

        weth.mint(address(this), 1_000 ether);
        husd.mint(address(this), 1_000 ether);
        usdc.mint(address(this), 5_000_000e6);
        usdt.mint(address(this), 5_000_000e6);

        weth.approve(address(router), type(uint256).max);
        husd.approve(address(router), type(uint256).max);
        usdc.approve(address(router), type(uint256).max);
        usdt.approve(address(router), type(uint256).max);
    }

    function testAddAndRemoveLiquidityVolatile() external {
        (uint256 amountA, uint256 amountB, uint256 liquidity) = router.addLiquidity(
            address(weth),
            address(husd),
            false,
            100 ether,
            100 ether,
            99 ether,
            99 ether,
            address(this),
            block.timestamp + 1
        );

        assertEq(amountA, 100 ether);
        assertEq(amountB, 100 ether);
        assertGt(liquidity, 0);

        SyntraLPToken lpToken = SyntraLPToken(SyntraVolatilePool(factory.getPool(address(weth), address(husd), false)).lpTokenContract());
        lpToken.approve(address(router), liquidity);

        (uint256 amount0, uint256 amount1) = router.removeLiquidity(
            address(weth),
            address(husd),
            false,
            liquidity,
            90 ether,
            90 ether,
            address(this),
            block.timestamp + 1
        );

        assertGt(amount0, 0);
        assertGt(amount1, 0);
    }

    function testSwapExactTokensForTokensWithReferral() external {
        router.addLiquidity(
            address(weth),
            address(husd),
            false,
            200 ether,
            200 ether,
            0,
            0,
            address(this),
            block.timestamp + 1
        );

        SyntraRouter.Route[] memory routes = new SyntraRouter.Route[](1);
        routes[0] = SyntraRouter.Route({tokenIn: address(weth), tokenOut: address(husd), stable: false});

        vm.expectEmit(true, true, false, true);
        emit SyntraRouter.ReferralUsed(address(0xABC), address(this), 10 ether);
        router.swapExactTokensForTokens(10 ether, 0, routes, address(this), address(0xABC), block.timestamp + 1);
    }

    function testSwapTokensForExactTokensStable() external {
        router.addLiquidity(
            address(usdc),
            address(usdt),
            true,
            2_000_000e6,
            2_000_000e6,
            0,
            0,
            address(this),
            block.timestamp + 1
        );

        SyntraRouter.Route[] memory routes = new SyntraRouter.Route[](1);
        routes[0] = SyntraRouter.Route({tokenIn: address(usdc), tokenOut: address(usdt), stable: true});

        router.swapTokensForExactTokens(100_000e6, 150_000e6, routes, address(this), address(0), block.timestamp + 1);
    }
}
