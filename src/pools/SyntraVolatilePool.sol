// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {IERC20} from "../interfaces/IERC20.sol";
import {ISyntraConfigRegistry} from "../interfaces/ISyntraConfigRegistry.sol";
import {ISyntraFeeVault} from "../interfaces/ISyntraFeeVault.sol";
import {SyntraLPToken} from "../tokens/SyntraLPToken.sol";

/// @title SyntraVolatilePool
/// @notice Constant-product AMM pool with configurable fee split and TWAP tracking.
contract SyntraVolatilePool {
    uint256 public constant MINIMUM_LIQUIDITY = 1000;
    uint256 internal constant BPS = 10_000;

    error SyntraVolatilePool__InsufficientLiquidityMinted();
    error SyntraVolatilePool__InsufficientLiquidityBurned();
    error SyntraVolatilePool__InsufficientInputAmount();
    error SyntraVolatilePool__InsufficientLiquidity();
    error SyntraVolatilePool__InvalidTo();
    error SyntraVolatilePool__K();
    error SyntraVolatilePool__Overflow();
    error SyntraVolatilePool__BlockedAddress();
    error SyntraVolatilePool__OnlyFactory();
    error SyntraVolatilePool__ZeroAddress();
    error SyntraVolatilePool__UnsupportedCallback();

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

    uint256 private unlocked = 1;
    modifier lock() {
        require(unlocked == 1, "LOCKED");
        unlocked = 0;
        _;
        unlocked = 1;
    }

    constructor(address token0_, address token1_, address configRegistry_, address feeVault_) {
        if (token0_ == address(0) || token1_ == address(0)) revert SyntraVolatilePool__ZeroAddress();
        if (configRegistry_ == address(0) || feeVault_ == address(0)) revert SyntraVolatilePool__ZeroAddress();

        factory = msg.sender;
        token0 = token0_;
        token1 = token1_;
        configRegistry = configRegistry_;
        feeVault = feeVault_;

        string memory symbol0 = IERC20(token0_).symbol();
        string memory symbol1 = IERC20(token1_).symbol();
        string memory name = string(abi.encodePacked("Syntra LP ", symbol0, "/", symbol1));
        string memory symbol = string(abi.encodePacked("sLP-", symbol0, "-", symbol1));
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

        bool zeroForOne;
        if (tokenIn == token0) {
            zeroForOne = true;
        } else if (tokenIn == token1) {
            zeroForOne = false;
        } else {
            revert SyntraVolatilePool__InvalidTo();
        }

        uint256 reserveIn = zeroForOne ? _reserve0 : _reserve1;
        uint256 reserveOut = zeroForOne ? _reserve1 : _reserve0;
        if (reserveIn == 0 || reserveOut == 0) return 0;

        uint256 amountInWithFee = amountIn * (BPS - swapFeeBps);
        uint256 numerator = amountInWithFee * reserveOut;
        uint256 denominator = reserveIn * BPS + amountInWithFee;
        amountOut = denominator == 0 ? 0 : numerator / denominator;
    }

    function getAmountIn(uint256 amountOut, address tokenOut) external view returns (uint256 amountIn) {
        if (amountOut == 0) return 0;
        (uint112 _reserve0, uint112 _reserve1,) = getReserves();
        (uint256 swapFeeBps,,) = ISyntraConfigRegistry(configRegistry).feeConfig();

        bool zeroForOne;
        if (tokenOut == token1) {
            zeroForOne = true;
        } else if (tokenOut == token0) {
            zeroForOne = false;
        } else {
            revert SyntraVolatilePool__InvalidTo();
        }

        uint256 reserveIn = zeroForOne ? _reserve0 : _reserve1;
        uint256 reserveOut = zeroForOne ? _reserve1 : _reserve0;
        if (amountOut >= reserveOut) revert SyntraVolatilePool__InsufficientLiquidity();

        uint256 numerator = reserveIn * amountOut * BPS;
        uint256 denominator = (reserveOut - amountOut) * (BPS - swapFeeBps);
        amountIn = denominator == 0 ? type(uint256).max : numerator / denominator + 1;
    }

    function setConfigRegistry(address newRegistry) external {
        if (msg.sender != factory) revert SyntraVolatilePool__OnlyFactory();
        if (newRegistry == address(0)) revert SyntraVolatilePool__ZeroAddress();
        configRegistry = newRegistry;
    }

    function setFeeVault(address newVault) external {
        if (msg.sender != factory) revert SyntraVolatilePool__OnlyFactory();
        if (newVault == address(0)) revert SyntraVolatilePool__ZeroAddress();
        feeVault = newVault;
    }

    function mint(address to) external lock returns (uint256 liquidity) {
        _enforceNotBlocked(msg.sender);
        _enforceNotBlocked(to);

        (uint112 _reserve0, uint112 _reserve1,) = getReserves();
        uint256 balance0 = IERC20(token0).balanceOf(address(this));
        uint256 balance1 = IERC20(token1).balanceOf(address(this));
        uint256 amount0 = balance0 - _reserve0;
        uint256 amount1 = balance1 - _reserve1;

        SyntraLPToken lp = lpTokenContract;
        uint256 _totalSupply = lp.totalSupply();
        if (_totalSupply == 0) {
            liquidity = _sqrt(amount0 * amount1) - MINIMUM_LIQUIDITY;
            if (liquidity == 0) revert SyntraVolatilePool__InsufficientLiquidityMinted();
            lp.mint(address(0), MINIMUM_LIQUIDITY);
        } else {
            liquidity = _min((amount0 * _totalSupply) / _reserve0, (amount1 * _totalSupply) / _reserve1);
        }

        if (liquidity == 0) revert SyntraVolatilePool__InsufficientLiquidityMinted();

        lp.mint(to, liquidity);

        _update(balance0, balance1, _reserve0, _reserve1);
        emit Mint(msg.sender, amount0, amount1, liquidity);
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
        if (amount0 == 0 || amount1 == 0) revert SyntraVolatilePool__InsufficientLiquidityBurned();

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
        if (amount0Out == 0 && amount1Out == 0) revert SyntraVolatilePool__InsufficientLiquidity();
        if (data.length != 0) revert SyntraVolatilePool__UnsupportedCallback();

        (uint112 _reserve0, uint112 _reserve1,) = getReserves();
        if (amount0Out > _reserve0 || amount1Out > _reserve1) revert SyntraVolatilePool__InsufficientLiquidity();
        if (to == token0 || to == token1) revert SyntraVolatilePool__InvalidTo();

        if (amount0Out > 0) _safeTransfer(token0, to, amount0Out);
        if (amount1Out > 0) _safeTransfer(token1, to, amount1Out);

        uint256 balance0 = IERC20(token0).balanceOf(address(this));
        uint256 balance1 = IERC20(token1).balanceOf(address(this));

        uint256 amount0In = balance0 > (_reserve0 - amount0Out) ? balance0 - (_reserve0 - amount0Out) : 0;
        uint256 amount1In = balance1 > (_reserve1 - amount1Out) ? balance1 - (_reserve1 - amount1Out) : 0;
        if (amount0In == 0 && amount1In == 0) revert SyntraVolatilePool__InsufficientInputAmount();

        (uint256 swapFeeBps, uint256 protocolShareBps,) = ISyntraConfigRegistry(configRegistry).feeConfig();

        uint256 balance0Adjusted = balance0 * BPS - amount0In * swapFeeBps;
        uint256 balance1Adjusted = balance1 * BPS - amount1In * swapFeeBps;
        if (balance0Adjusted * balance1Adjusted < uint256(_reserve0) * uint256(_reserve1) * BPS * BPS) {
            revert SyntraVolatilePool__K();
        }

        uint256 protocolFee0 = (amount0In * protocolShareBps) / BPS;
        uint256 protocolFee1 = (amount1In * protocolShareBps) / BPS;

        if (protocolFee0 > 0) {
            balance0 -= protocolFee0;
            _accrueProtocolFee(token0, protocolFee0);
        }
        if (protocolFee1 > 0) {
            balance1 -= protocolFee1;
            _accrueProtocolFee(token1, protocolFee1);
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

    function _update(uint256 balance0, uint256 balance1, uint112 _reserve0, uint112 _reserve1) private {
        if (balance0 > type(uint112).max || balance1 > type(uint112).max) revert SyntraVolatilePool__Overflow();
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

    function _sqrt(uint256 y) private pure returns (uint256 z) {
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

    function _min(uint256 x, uint256 y) private pure returns (uint256) {
        return x < y ? x : y;
    }

    function _accrueProtocolFee(address token, uint256 amount) private {
        _safeTransfer(token, feeVault, amount);
        ISyntraFeeVault(feeVault).notifyFeeReceived(token, amount);
        emit FeeAccrued(token, amount);
    }

    function _safeTransfer(address token, address to, uint256 amount) private {
        if (amount == 0) return;
        (bool success, bytes memory data) = token.call(abi.encodeWithSelector(IERC20.transfer.selector, to, amount));
        require(success && (data.length == 0 || abi.decode(data, (bool))), "TRANSFER_FAILED");
    }

    function _enforceNotBlocked(address account) private view {
        if (account == address(0)) revert SyntraVolatilePool__InvalidTo();
        if (ISyntraConfigRegistry(configRegistry).blocklisted(account)) {
            revert SyntraVolatilePool__BlockedAddress();
        }
    }
}
