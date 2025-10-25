// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {Test} from "forge-std/Test.sol";
import {SyntraFactory} from "../../src/factory/SyntraFactory.sol";
import {SyntraConfigRegistry} from "../../src/config/SyntraConfigRegistry.sol";
import {SyntraFeeVault} from "../../src/config/SyntraFeeVault.sol";
import {SyntraVolatilePool} from "../../src/pools/SyntraVolatilePool.sol";
import {SyntraLPToken} from "../../src/tokens/SyntraLPToken.sol";
import {MockERC20} from "../utils/MockERC20.sol";

contract SyntraVolatilePoolTest is Test {
    SyntraFactory internal factory;
    SyntraConfigRegistry internal registry;
    SyntraFeeVault internal feeVault;
    MockERC20 internal token0;
    MockERC20 internal token1;
    SyntraVolatilePool internal pool;
    SyntraLPToken internal lpToken;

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
        factory.setOperator(address(this), true);
        token0 = new MockERC20("Token0", "TK0", 18);
        token1 = new MockERC20("Token1", "TK1", 18);

        factory.setTokenWhitelist(address(token0), true);
        factory.setTokenWhitelist(address(token1), true);

        address poolAddr = factory.createPool(address(token0), address(token1), false, 0);
        pool = SyntraVolatilePool(poolAddr);
        lpToken = pool.lpTokenContract();

        vm.prank(owner);
        feeVault.setOperator(poolAddr, true);
    }

    function testMintAndBurnLiquidity() external {
        token0.mint(address(this), 1000 ether);
        token1.mint(address(this), 1000 ether);

        token0.transfer(address(pool), 1000 ether);
        token1.transfer(address(pool), 1000 ether);

        pool.mint(address(this));
        assertGt(lpToken.balanceOf(address(this)), 0);

        uint256 liquidity = lpToken.balanceOf(address(this));
        lpToken.transfer(address(pool), liquidity);
        (uint256 amount0, uint256 amount1) = pool.burn(address(this));
        assertGt(amount0, 0);
        assertGt(amount1, 0);
    }

    function testSwapAccruesProtocolFee() external {
        token0.mint(address(this), 10_000 ether);
        token1.mint(address(this), 10_000 ether);

        token0.transfer(address(pool), 5_000 ether);
        token1.transfer(address(pool), 5_000 ether);
        pool.mint(address(this));

        // Provide counterparty liquidity so swap has reserves.
        token0.mint(address(0xB0B), 1_000 ether);
        vm.prank(address(0xB0B));
        token0.transfer(address(pool), 100 ether);

        vm.prank(address(0xB0B));
        pool.swap(0, 90 ether, address(0xB0B), "");

        assertGt(feeVault.accruedByToken(address(token0)), 0);
    }

    function testBlocklistPreventsSwap() external {
        token0.mint(address(this), 1000 ether);
        token1.mint(address(this), 1000 ether);
        token0.transfer(address(pool), 500 ether);
        token1.transfer(address(pool), 500 ether);
        pool.mint(address(this));

        vm.prank(owner);
        registry.setBlocklisted(address(0xCAFE), true);

        vm.prank(address(0xCAFE));
        vm.expectRevert(SyntraVolatilePool.SyntraVolatilePool__BlockedAddress.selector);
        pool.swap(0, 10 ether, address(0xCAFE), "");
    }

    function testQuoteHelpers() external {
        token0.mint(address(this), 1_000 ether);
        token1.mint(address(this), 1_000 ether);
        token0.transfer(address(pool), 500 ether);
        token1.transfer(address(pool), 500 ether);
        pool.mint(address(this));

        uint256 out = pool.getAmountOut(10 ether, address(token0));
        assertGt(out, 0);
        uint256 inAmount = pool.getAmountIn(out, address(token1));
        assertGe(inAmount, 10 ether - 1e15);
    }
}
