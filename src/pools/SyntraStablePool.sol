// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {IERC20} from "../interfaces/IERC20.sol";
import {ISyntraConfigRegistry} from "../interfaces/ISyntraConfigRegistry.sol";
import {ISyntraFeeVault} from "../interfaces/ISyntraFeeVault.sol";
import {SyntraLPToken} from "../tokens/SyntraLPToken.sol";

/// @title SyntraStablePool
/// @notice Two-asset stable swap pool with amplification coefficient and TWAP tracking.
contract SyntraStablePool {
    uint256 public constant MINIMUM_LIQUIDITY = 1000;
    uint256 internal constant BPS = 10_000;
    uint256 internal constant A_PRECISION = 100;
    uint256 internal constant PRECISION = 1e18;

    error SyntraStablePool__InsufficientLiquidityMinted();
    error SyntraStablePool__InsufficientLiquidityBurned();
    error SyntraStablePool__InsufficientInputAmount();
    error SyntraStablePool__InsufficientLiquidity();
    error SyntraStablePool__InvalidTo();
    error SyntraStablePool__Overflow();
    error SyntraStablePool__BlockedAddress();
    error SyntraStablePool__OnlyFactory();
    error SyntraStablePool__ZeroAddress();
    error SyntraStablePool__UnsupportedCallback();
    error SyntraStablePool__UnsupportedDecimals();

    event Mint(address indexed sender, uint256 amount0, uint256 amount1, uint256 liquidity);
    event Burn(address indexed sender, uint256 amount0, uint256 amount1, address indexed to);
    event Swap(
        address indexed sender,
        address indexed to,
        uint256 amount0In,
        uint256 amount1In,
        uint256 amount0Out,
        uint256 amount1Out
    );
    event Sync(uint112 reserve0, uint112 reserve1);
    event FeeAccrued(address indexed token, uint256 amount);

    address public immutable factory;
    address public token0;
    address public token1;

    address public feeVault;
    address public configRegistry;

    SyntraLPToken public immutable lpTokenContract;

    uint112 private reserve0;
    uint112 private reserve1;
    uint32 private blockTimestampLast;

    uint256 public price0CumulativeLast;
    uint256 public price1CumulativeLast;

    uint256 public amplification; // scaled by A_PRECISION

    uint8 public immutable decimals0;
    uint8 public immutable decimals1;
    uint256 private immutable precision0;
    uint256 private immutable precision1;

    uint256 private unlocked = 1;
    modifier lock() {
        require(unlocked == 1, "LOCKED");
        unlocked = 0;
        _;
        unlocked = 1;
    }

    constructor(
        address token0_,
        address token1_,
        address configRegistry_,
        address feeVault_,
        uint256 amplification_
    ) {
        if (token0_ == address(0) || token1_ == address(0)) revert SyntraStablePool__ZeroAddress();
        if (configRegistry_ == address(0) || feeVault_ == address(0)) revert SyntraStablePool__ZeroAddress();
        if (amplification_ < A_PRECISION) revert SyntraStablePool__InsufficientLiquidity();

        factory = msg.sender;
        token0 = token0_;
        token1 = token1_;
        configRegistry = configRegistry_;
        feeVault = feeVault_;
        amplification = amplification_;

        decimals0 = IERC20(token0_).decimals();
        decimals1 = IERC20(token1_).decimals();
        if (decimals0 > 18 || decimals1 > 18) revert SyntraStablePool__UnsupportedDecimals();
        precision0 = 10 ** (18 - decimals0);
        precision1 = 10 ** (18 - decimals1);

        string memory symbol0 = IERC20(token0_).symbol();
        string memory symbol1 = IERC20(token1_).symbol();
        string memory name = string(abi.encodePacked("Syntra Stable LP ", symbol0, "/", symbol1));
        string memory symbol = string(abi.encodePacked("sSLP-", symbol0, "-", symbol1));
        lpTokenContract = new SyntraLPToken(name, symbol, 18, address(this));
    }

    function getReserves() public view returns (uint112 _reserve0, uint112 _reserve1, uint32 _blockTimestampLast) {
        _reserve0 = reserve0;
        _reserve1 = reserve1;
        _blockTimestampLast = blockTimestampLast;
    }

    function lpToken() external view returns (address) {
        return address(lpTokenContract);
    }

    function getAmountOut(uint256 amountIn, address tokenIn) external view returns (uint256 amountOut) {
        if (amountIn == 0) return 0;
        (uint112 _reserve0, uint112 _reserve1,) = getReserves();
        (uint256 swapFeeBps,,) = ISyntraConfigRegistry(configRegistry).feeConfig();
        return _calculateAmountOut(amountIn, tokenIn, _reserve0, _reserve1, swapFeeBps);
    }

    function getAmountIn(uint256 amountOut, address tokenOut) external view returns (uint256 amountIn) {
        if (amountOut == 0) return 0;
        (uint112 _reserve0, uint112 _reserve1,) = getReserves();
        (uint256 swapFeeBps,,) = ISyntraConfigRegistry(configRegistry).feeConfig();
        return _calculateAmountIn(amountOut, tokenOut, _reserve0, _reserve1, swapFeeBps);
    }

    function setConfigRegistry(address newRegistry) external {
        if (msg.sender != factory) revert SyntraStablePool__OnlyFactory();
        if (newRegistry == address(0)) revert SyntraStablePool__ZeroAddress();
        configRegistry = newRegistry;
    }

    function setFeeVault(address newVault) external {
        if (msg.sender != factory) revert SyntraStablePool__OnlyFactory();
        if (newVault == address(0)) revert SyntraStablePool__ZeroAddress();
        feeVault = newVault;
    }

    function setAmplification(uint256 newAmplification) external {
        if (msg.sender != factory) revert SyntraStablePool__OnlyFactory();
        if (newAmplification < A_PRECISION) revert SyntraStablePool__InsufficientLiquidity();
        amplification = newAmplification;
    }

    function mint(address to) external lock returns (uint256 liquidity) {
        _enforceNotBlocked(msg.sender);
        _enforceNotBlocked(to);

        (uint112 _reserve0, uint112 _reserve1,) = getReserves();
        uint256 balance0 = IERC20(token0).balanceOf(address(this));
        uint256 balance1 = IERC20(token1).balanceOf(address(this));

        SyntraLPToken lp = lpTokenContract;
        uint256 _totalSupply = lp.totalSupply();

        uint256[2] memory xpOld = _xp(_reserve0, _reserve1);
        uint256[2] memory xpNew = _xp(balance0, balance1);
        if (_totalSupply == 0) {
            liquidity = _getD(xpNew) - MINIMUM_LIQUIDITY;
            if (liquidity <= 0) revert SyntraStablePool__InsufficientLiquidityMinted();
            lp.mint(address(0), MINIMUM_LIQUIDITY);
        } else {
            uint256 d0 = _getD(xpOld);
            uint256 d1 = _getD(xpNew);
            if (d1 <= d0) revert SyntraStablePool__InsufficientLiquidityMinted();
            liquidity = (lp.totalSupply() * (d1 - d0)) / d0;
        }

        if (liquidity == 0) revert SyntraStablePool__InsufficientLiquidityMinted();

        lp.mint(to, liquidity);
        _update(balance0, balance1, _reserve0, _reserve1);
        emit Mint(msg.sender, balance0 - _reserve0, balance1 - _reserve1, liquidity);
    }

    function burn(address to) external lock returns (uint256 amount0, uint256 amount1) {
        _enforceNotBlocked(msg.sender);
        _enforceNotBlocked(to);

        (uint112 _reserve0, uint112 _reserve1,) = getReserves();
        address token0_ = token0;
        address token1_ = token1;
        SyntraLPToken lp = lpTokenContract;

        uint256 liquidity = lp.balanceOf(address(this));
        uint256 balance0 = IERC20(token0_).balanceOf(address(this));
        uint256 balance1 = IERC20(token1_).balanceOf(address(this));

        uint256 _totalSupply = lp.totalSupply();
        amount0 = (liquidity * balance0) / _totalSupply;
        amount1 = (liquidity * balance1) / _totalSupply;
        if (amount0 == 0 && amount1 == 0) revert SyntraStablePool__InsufficientLiquidityBurned();

        lp.burn(address(this), liquidity);
        _safeTransfer(token0_, to, amount0);
        _safeTransfer(token1_, to, amount1);

        balance0 = IERC20(token0_).balanceOf(address(this));
        balance1 = IERC20(token1_).balanceOf(address(this));

        _update(balance0, balance1, _reserve0, _reserve1);
        emit Burn(msg.sender, amount0, amount1, to);
    }

    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external lock {
        _enforceNotBlocked(msg.sender);
        _enforceNotBlocked(to);
        if (amount0Out == 0 && amount1Out == 0) revert SyntraStablePool__InsufficientLiquidity();
        if (data.length != 0) revert SyntraStablePool__UnsupportedCallback();

        (uint112 _reserve0, uint112 _reserve1,) = getReserves();
        if (amount0Out > _reserve0 || amount1Out > _reserve1) revert SyntraStablePool__InsufficientLiquidity();
        if (to == token0 || to == token1) revert SyntraStablePool__InvalidTo();

        if (amount0Out > 0) _safeTransfer(token0, to, amount0Out);
        if (amount1Out > 0) _safeTransfer(token1, to, amount1Out);

        uint256 balance0 = IERC20(token0).balanceOf(address(this));
        uint256 balance1 = IERC20(token1).balanceOf(address(this));

        uint256 amount0In = balance0 > (_reserve0 - amount0Out) ? balance0 - (_reserve0 - amount0Out) : 0;
        uint256 amount1In = balance1 > (_reserve1 - amount1Out) ? balance1 - (_reserve1 - amount1Out) : 0;
        if (amount0In == 0 && amount1In == 0) revert SyntraStablePool__InsufficientInputAmount();
        if (amount0In > 0 && amount1In > 0) revert SyntraStablePool__InsufficientInputAmount();

        (uint256 swapFeeBps, uint256 protocolShareBps,) = ISyntraConfigRegistry(configRegistry).feeConfig();

        uint256 expectedOut;
        if (amount0In > 0) {
            expectedOut = _calculateAmountOut(amount0In, token0, _reserve0, _reserve1, swapFeeBps);
            if (expectedOut < amount1Out) revert SyntraStablePool__InsufficientLiquidity();
        } else {
            expectedOut = _calculateAmountOut(amount1In, token1, _reserve0, _reserve1, swapFeeBps);
            if (expectedOut < amount0Out) revert SyntraStablePool__InsufficientLiquidity();
        }

        uint256 protocolFee0;
        uint256 protocolFee1;
        if (amount0In > 0) {
            protocolFee0 = (amount0In * protocolShareBps) / BPS;
            if (protocolFee0 > 0) {
                balance0 -= protocolFee0;
                _accrueProtocolFee(token0, protocolFee0);
            }
        } else {
            protocolFee1 = (amount1In * protocolShareBps) / BPS;
            if (protocolFee1 > 0) {
                balance1 -= protocolFee1;
                _accrueProtocolFee(token1, protocolFee1);
            }
        }

        _update(balance0, balance1, _reserve0, _reserve1);
        emit Swap(msg.sender, to, amount0In, amount1In, amount0Out, amount1Out);
    }

    function skim(address to) external lock {
        _enforceNotBlocked(to);
        _safeTransfer(token0, to, IERC20(token0).balanceOf(address(this)) - reserve0);
        _safeTransfer(token1, to, IERC20(token1).balanceOf(address(this)) - reserve1);
    }

    function sync() external lock {
        _update(IERC20(token0).balanceOf(address(this)), IERC20(token1).balanceOf(address(this)), reserve0, reserve1);
    }

    function _calculateAmountOut(
        uint256 amountIn,
        address tokenIn,
        uint112 _reserve0,
        uint112 _reserve1,
        uint256 swapFeeBps
    ) internal view returns (uint256 amountOut) {
        if (amountIn == 0) return 0;
        bool zeroForOne;
        if (tokenIn == token0) {
            zeroForOne = true;
        } else if (tokenIn == token1) {
            zeroForOne = false;
        } else {
            revert SyntraStablePool__InvalidTo();
        }

        uint256[2] memory xp = _xp(_reserve0, _reserve1);
        uint256 amountInAdjusted = (amountIn * (BPS - swapFeeBps)) / BPS;
        if (zeroForOne) {
            uint256 x = xp[0] + amountInAdjusted * precision0;
            uint256 y = _getY(0, 1, x, xp);
            uint256 dy = xp[1] - y - 1;
            amountOut = dy / precision1;
        } else {
            uint256 x = xp[1] + amountInAdjusted * precision1;
            uint256 y = _getY(1, 0, x, xp);
            uint256 dy = xp[0] - y - 1;
            amountOut = dy / precision0;
        }
    }

    function _calculateAmountIn(
        uint256 amountOut,
        address tokenOut,
        uint112 _reserve0,
        uint112 _reserve1,
        uint256 swapFeeBps
    ) internal view returns (uint256 amountIn) {
        if (amountOut == 0) return 0;
        bool outIsToken0;
        if (tokenOut == token0) {
            outIsToken0 = true;
        } else if (tokenOut == token1) {
            outIsToken0 = false;
        } else {
            revert SyntraStablePool__InvalidTo();
        }

        uint256[2] memory xp = _xp(_reserve0, _reserve1);
        uint256 precision = outIsToken0 ? precision0 : precision1;
        uint256 reserveOut = outIsToken0 ? xp[0] : xp[1];
        uint256 target = amountOut * precision;
        if (target >= reserveOut) revert SyntraStablePool__InsufficientLiquidity();

        uint256 maxIterations = 256;
        uint256 low = 0;
        uint256 high = (outIsToken0 ? uint256(_reserve1) : uint256(_reserve0)) * 1e12 + 1;
        for (uint256 i = 0; i < maxIterations; i++) {
            uint256 mid = (low + high) / 2;
            uint256 outAmount = _calculateAmountOut(mid, outIsToken0 ? token1 : token0, _reserve0, _reserve1, swapFeeBps);
            if (outAmount >= amountOut) {
                high = mid;
            } else {
                low = mid + 1;
            }
            if (high <= low + 1) break;
        }
        amountIn = high;
    }

    function _xp(uint256 _reserve0, uint256 _reserve1) internal view returns (uint256[2] memory xp) {
        xp[0] = uint256(_reserve0) * precision0;
        xp[1] = uint256(_reserve1) * precision1;
    }

    function _getD(uint256[2] memory xp) internal view returns (uint256 D) {
        uint256 S = xp[0] + xp[1];
        if (S == 0) {
            return 0;
        }
        D = S;
        uint256 Ann = amplification * 2;
        for (uint256 i = 0; i < 255; i++) {
            uint256 D_P = D;
            D_P = (D_P * D) / (xp[0] * 2);
            D_P = (D_P * D) / (xp[1] * 2);
            uint256 Dprev = D;
            uint256 numerator = (Ann * S / A_PRECISION + D_P * 2) * D;
            uint256 denominator = ((Ann - A_PRECISION) * D / A_PRECISION) + D_P * 3;
            D = numerator / denominator;
            if (D > Dprev ? D - Dprev <= 1 : Dprev - D <= 1) {
                break;
            }
        }
    }

    function _getY(
        uint256 i,
        uint256 j,
        uint256 x,
        uint256[2] memory xp
    ) internal view returns (uint256 y) {
        uint256 D = _getD(xp);
        uint256 Ann = amplification * 2;
        uint256 c = D;
        uint256 S_;
        for (uint256 idx = 0; idx < 2; idx++) {
            uint256 _x;
            if (idx == i) {
                _x = x;
            } else if (idx == j) {
                _x = xp[idx];
            } else {
                _x = xp[idx];
            }
            if (idx != j) {
                S_ += _x;
                c = (c * D) / (_x * 2);
            }
        }
        c = (c * A_PRECISION) / Ann;
        uint256 b = S_ + (D * A_PRECISION) / Ann;
        y = D;
        for (uint256 _i = 0; _i < 255; _i++) {
            uint256 yPrev = y;
            uint256 numerator = y * y + c * D;
            uint256 denominator = 2 * y + b - D;
            y = numerator / denominator;
            if (y > yPrev ? y - yPrev <= 1 : yPrev - y <= 1) {
                break;
            }
        }
    }

    function _update(uint256 balance0, uint256 balance1, uint112 _reserve0, uint112 _reserve1) private {
        if (balance0 > type(uint112).max || balance1 > type(uint112).max) revert SyntraStablePool__Overflow();
        uint32 blockTimestamp = uint32(block.timestamp % 2 ** 32);
        uint32 timeElapsed = blockTimestamp - blockTimestampLast;
        if (timeElapsed > 0 && _reserve0 != 0 && _reserve1 != 0) {
            price0CumulativeLast += uint256(_uqdiv(_encode(_reserve1), _reserve0)) * timeElapsed;
            price1CumulativeLast += uint256(_uqdiv(_encode(_reserve0), _reserve1)) * timeElapsed;
        }
        reserve0 = uint112(balance0);
        reserve1 = uint112(balance1);
        blockTimestampLast = blockTimestamp;
        emit Sync(reserve0, reserve1);
    }

    function _encode(uint112 y) private pure returns (uint224 z) {
        z = uint224(y) << 112;
    }

    function _uqdiv(uint224 x, uint112 y) private pure returns (uint224) {
        return x / y;
    }

    function _safeTransfer(address token, address to, uint256 amount) private {
        if (amount == 0) return;
        (bool success, bytes memory data) = token.call(abi.encodeWithSelector(IERC20.transfer.selector, to, amount));
        require(success && (data.length == 0 || abi.decode(data, (bool))), "TRANSFER_FAILED");
    }

    function _accrueProtocolFee(address token, uint256 amount) private {
        _safeTransfer(token, feeVault, amount);
        ISyntraFeeVault(feeVault).notifyFeeReceived(token, amount);
        emit FeeAccrued(token, amount);
    }

    function _enforceNotBlocked(address account) private view {
        if (account == address(0)) revert SyntraStablePool__InvalidTo();
        if (ISyntraConfigRegistry(configRegistry).blocklisted(account)) {
            revert SyntraStablePool__BlockedAddress();
        }
    }
}
