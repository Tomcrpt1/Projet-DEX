// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {IERC20} from "../interfaces/IERC20.sol";
import {ISyntraConfigRegistry} from "../interfaces/ISyntraConfigRegistry.sol";
import {ISyntraLiquidityPool} from "../interfaces/ISyntraLiquidityPool.sol";
import {SyntraFactory} from "../factory/SyntraFactory.sol";

interface IERC20Permit {
    function permit(
        address owner,
        address spender,
        uint256 value,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external;
}

/// @title SyntraRouter
/// @notice User-facing router for Syntra pools handling swaps and liquidity operations.
contract SyntraRouter {
    struct Route {
        address tokenIn;
        address tokenOut;
        bool stable;
    }

    struct PermitData {
        address token;
        uint256 value;
        uint256 deadline;
        uint8 v;
        bytes32 r;
        bytes32 s;
    }

    error SyntraRouter__Expired();
    error SyntraRouter__InvalidAmount();
    error SyntraRouter__PoolNotFound();
    error SyntraRouter__ZeroAddress();
    error SyntraRouter__Blocked();
    error SyntraRouter__InvalidRoute();
    error SyntraRouter__InsufficientOutput();

    event ReferralUsed(address indexed referrer, address indexed trader, uint256 amountIn);

    SyntraFactory public immutable factory;
    ISyntraConfigRegistry public immutable configRegistry;

    constructor(address factory_, address configRegistry_) {
        if (factory_ == address(0) || configRegistry_ == address(0)) revert SyntraRouter__ZeroAddress();
        factory = SyntraFactory(factory_);
        configRegistry = ISyntraConfigRegistry(configRegistry_);
    }

    function batchPermit(PermitData[] calldata permits) external {
        uint256 len = permits.length;
        for (uint256 i = 0; i < len; ++i) {
            PermitData calldata permitData = permits[i];
            IERC20Permit(permitData.token).permit(
                msg.sender,
                address(this),
                permitData.value,
                permitData.deadline,
                permitData.v,
                permitData.r,
                permitData.s
            );
        }
    }

    function quoteAddLiquidity(
        address tokenA,
        address tokenB,
        bool stable,
        uint256 amountADesired,
        uint256 amountBDesired
    ) public view returns (uint256 amountA, uint256 amountB, uint256 liquidity) {
        (address pool, bool zeroForOne) = _getPool(tokenA, tokenB, stable);
        if (amountADesired == 0 || amountBDesired == 0) revert SyntraRouter__InvalidAmount();

        (uint112 reserve0, uint112 reserve1,) = ISyntraLiquidityPool(pool).getReserves();
        IERC20 lpToken = IERC20(ISyntraLiquidityPool(pool).lpToken());
        uint256 totalSupply = lpToken.totalSupply();

        if (totalSupply == 0) {
            amountA = amountADesired;
            amountB = amountBDesired;
        } else if (zeroForOne) {
            amountB = (amountADesired * reserve1) / reserve0;
            if (amountB > amountBDesired) {
                amountB = amountBDesired;
                amountA = (amountBDesired * reserve0) / reserve1;
            } else {
                amountA = amountADesired;
            }
        } else {
            amountA = (amountBDesired * reserve0) / reserve1;
            if (amountA > amountADesired) {
                amountA = amountADesired;
                amountB = (amountADesired * reserve1) / reserve0;
            } else {
                amountB = amountBDesired;
            }
        }

        if (totalSupply == 0) {
            liquidity = _sqrt(amountA * amountB);
        } else {
            liquidity = _min((amountA * totalSupply) / reserve0, (amountB * totalSupply) / reserve1);
        }
    }

    function addLiquidity(
        address tokenA,
        address tokenB,
        bool stable,
        uint256 amountADesired,
        uint256 amountBDesired,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    ) external returns (uint256 amountA, uint256 amountB, uint256 liquidity) {
        _enforceNotBlocked(msg.sender);
        _enforceNotBlocked(to);
        if (block.timestamp > deadline) revert SyntraRouter__Expired();
        (address pool,) = _getPool(tokenA, tokenB, stable);

        (amountA, amountB,) = quoteAddLiquidity(tokenA, tokenB, stable, amountADesired, amountBDesired);
        if (amountA < amountAMin || amountB < amountBMin) revert SyntraRouter__InvalidAmount();

        _safeTransferFrom(tokenA, msg.sender, pool, amountA);
        _safeTransferFrom(tokenB, msg.sender, pool, amountB);

        liquidity = ISyntraLiquidityPool(pool).mint(to);
        if (liquidity == 0) revert SyntraRouter__InvalidAmount();
    }

    function removeLiquidity(
        address tokenA,
        address tokenB,
        bool stable,
        uint256 liquidity,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    ) external returns (uint256 amountA, uint256 amountB) {
        _enforceNotBlocked(msg.sender);
        _enforceNotBlocked(to);
        if (block.timestamp > deadline) revert SyntraRouter__Expired();
        (address pool,) = _getPool(tokenA, tokenB, stable);

        address lpToken = ISyntraLiquidityPool(pool).lpToken();
        _safeTransferFrom(lpToken, msg.sender, pool, liquidity);

        (uint256 amount0, uint256 amount1) = ISyntraLiquidityPool(pool).burn(to);

        (address token0, address token1) = _pairTokens(pool);
        if (tokenA == token0) {
            amountA = amount0;
            amountB = amount1;
        } else {
            amountA = amount1;
            amountB = amount0;
        }
        if (amountA < amountAMin || amountB < amountBMin) revert SyntraRouter__InvalidAmount();
    }

    function swapExactTokensForTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        Route[] calldata routes,
        address to,
        address referrer,
        uint256 deadline
    ) external returns (uint256[] memory amounts) {
        _enforceNotBlocked(msg.sender);
        _enforceNotBlocked(to);
        if (referrer != address(0)) _enforceNotBlocked(referrer);
        if (block.timestamp > deadline) revert SyntraRouter__Expired();
        if (amountIn == 0 || routes.length == 0) revert SyntraRouter__InvalidAmount();

        amounts = new uint256[](routes.length + 1);
        amounts[0] = amountIn;

        for (uint256 i = 0; i < routes.length; ++i) {
            Route calldata route = routes[i];
            (address pool, bool zeroForOne) = _getPool(route.tokenIn, route.tokenOut, route.stable);
            uint256 amountOut = ISyntraLiquidityPool(pool).getAmountOut(amounts[i], route.tokenIn);
            if (amountOut == 0) revert SyntraRouter__InsufficientOutput();
            address recipient = i == routes.length - 1 ? to : _nextPool(routes, i + 1);

            if (i == 0) {
                _safeTransferFrom(route.tokenIn, msg.sender, pool, amounts[i]);
            }

            (uint256 amount0Out, uint256 amount1Out) = zeroForOne
                ? (uint256(0), amountOut)
                : (amountOut, uint256(0));

            ISyntraLiquidityPool(pool).swap(amount0Out, amount1Out, recipient, new bytes(0));
            amounts[i + 1] = amountOut;
        }

        if (amounts[amounts.length - 1] < amountOutMin) revert SyntraRouter__InsufficientOutput();

        if (referrer != address(0)) {
            emit ReferralUsed(referrer, msg.sender, amountIn);
        }
    }

    function swapTokensForExactTokens(
        uint256 amountOut,
        uint256 amountInMax,
        Route[] calldata routes,
        address to,
        address referrer,
        uint256 deadline
    ) external returns (uint256[] memory amounts) {
        _enforceNotBlocked(msg.sender);
        _enforceNotBlocked(to);
        if (referrer != address(0)) _enforceNotBlocked(referrer);
        if (block.timestamp > deadline) revert SyntraRouter__Expired();
        if (amountOut == 0 || routes.length == 0) revert SyntraRouter__InvalidAmount();

        amounts = new uint256[](routes.length + 1);
        amounts[amounts.length - 1] = amountOut;

        for (uint256 i = routes.length; i > 0; --i) {
            Route calldata route = routes[i - 1];
            (address pool,) = _getPool(route.tokenIn, route.tokenOut, route.stable);
            uint256 amountIn = ISyntraLiquidityPool(pool).getAmountIn(amounts[i], route.tokenOut);
            if (amountIn == 0) revert SyntraRouter__InsufficientOutput();
            amounts[i - 1] = amountIn;
        }

        if (amounts[0] > amountInMax) revert SyntraRouter__InvalidAmount();

        for (uint256 i = 0; i < routes.length; ++i) {
            Route calldata route = routes[i];
            (address pool, bool zeroForOne) = _getPool(route.tokenIn, route.tokenOut, route.stable);
            address recipient = i == routes.length - 1 ? to : _nextPool(routes, i + 1);

            if (i == 0) {
                _safeTransferFrom(route.tokenIn, msg.sender, pool, amounts[0]);
            }

            (uint256 amount0Out, uint256 amount1Out) = zeroForOne
                ? (uint256(0), amounts[i + 1])
                : (amounts[i + 1], uint256(0));

            ISyntraLiquidityPool(pool).swap(amount0Out, amount1Out, recipient, new bytes(0));
        }

        if (referrer != address(0)) {
            emit ReferralUsed(referrer, msg.sender, amounts[0]);
        }
    }

    function _getPool(address tokenA, address tokenB, bool stable) internal view returns (address pool, bool zeroForOne) {
        if (tokenA == address(0) || tokenB == address(0)) revert SyntraRouter__ZeroAddress();
        pool = factory.getPool(tokenA, tokenB, stable);
        if (pool == address(0)) revert SyntraRouter__PoolNotFound();
        (address token0, address token1) = _pairTokens(pool);
        if (tokenA == token0 && tokenB == token1) {
            zeroForOne = true;
        } else if (tokenA == token1 && tokenB == token0) {
            zeroForOne = false;
        } else {
            revert SyntraRouter__InvalidRoute();
        }
    }

    function _nextPool(Route[] calldata routes, uint256 index) internal view returns (address) {
        if (index >= routes.length) revert SyntraRouter__InvalidRoute();
        (address pool,) = _getPool(routes[index].tokenIn, routes[index].tokenOut, routes[index].stable);
        return pool;
    }

    function _pairTokens(address pool) internal view returns (address token0, address token1) {
        token0 = ISyntraLiquidityPool(pool).token0();
        token1 = ISyntraLiquidityPool(pool).token1();
    }

    function _safeTransferFrom(address token, address from, address to, uint256 amount) internal {
        if (amount == 0) return;
        bool success = IERC20(token).transferFrom(from, to, amount);
        require(success, "TRANSFER_FAILED");
    }

    function _enforceNotBlocked(address account) internal view {
        if (account == address(0)) revert SyntraRouter__ZeroAddress();
        if (configRegistry.blocklisted(account)) revert SyntraRouter__Blocked();
    }

    function _min(uint256 x, uint256 y) internal pure returns (uint256) {
        return x < y ? x : y;
    }

    function _sqrt(uint256 y) internal pure returns (uint256 z) {
        if (y > 3) {
            z = y;
            uint256 x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }
}
