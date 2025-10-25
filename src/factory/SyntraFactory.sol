// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {AccessControlled} from "../utils/AccessControlled.sol";
import {SyntraVolatilePool} from "../pools/SyntraVolatilePool.sol";
import {SyntraStablePool} from "../pools/SyntraStablePool.sol";

/// @title SyntraFactory
/// @notice Deploys Syntra liquidity pools and maintains registry metadata.
contract SyntraFactory is AccessControlled {
    error SyntraFactory__IdenticalAddresses();
    error SyntraFactory__PoolExists();
    error SyntraFactory__TokenNotWhitelisted();
    error SyntraFactory__InvalidAmplification();

    event PoolCreated(
        address indexed token0,
        address indexed token1,
        bool stable,
        address pool,
        uint256 index
    );
    event TokenWhitelistUpdated(address indexed token, bool status, address indexed caller);
    event RouterUpdated(address indexed router);
    event FeeVaultUpdated(address indexed feeVault);
    event ConfigRegistryUpdated(address indexed configRegistry);

    address public router;
    address public configRegistry;
    address public feeVault;

    mapping(address => bool) public tokenWhitelist;
    mapping(address => mapping(address => mapping(bool => address))) public getPool;
    address[] public allPools;

    constructor(address owner_, address router_, address configRegistry_, address feeVault_)
        AccessControlled(owner_)
    {
        if (router_ == address(0) || configRegistry_ == address(0) || feeVault_ == address(0)) {
            revert AccessControlled__ZeroAddress();
        }
        router = router_;
        configRegistry = configRegistry_;
        feeVault = feeVault_;
    }

    function allPoolsLength() external view returns (uint256) {
        return allPools.length;
    }

    function setRouter(address newRouter) external onlyOwner {
        if (newRouter == address(0)) revert AccessControlled__ZeroAddress();
        router = newRouter;
        emit RouterUpdated(newRouter);
    }

    function setConfigRegistry(address newRegistry) external onlyOwner {
        if (newRegistry == address(0)) revert AccessControlled__ZeroAddress();
        configRegistry = newRegistry;
        emit ConfigRegistryUpdated(newRegistry);
    }

    function setFeeVault(address newFeeVault) external onlyOwner {
        if (newFeeVault == address(0)) revert AccessControlled__ZeroAddress();
        feeVault = newFeeVault;
        emit FeeVaultUpdated(newFeeVault);
    }

    function setTokenWhitelist(address token, bool status) external onlyAuthorized {
        if (token == address(0)) revert AccessControlled__ZeroAddress();
        tokenWhitelist[token] = status;
        emit TokenWhitelistUpdated(token, status, msg.sender);
    }

    function createPool(address tokenA, address tokenB, bool stable, uint256 amplification)
        external
        onlyAuthorized
        returns (address pool)
    {
        if (tokenA == tokenB) revert SyntraFactory__IdenticalAddresses();
        if (!stable && amplification != 0) revert SyntraFactory__InvalidAmplification();
        if (stable && amplification == 0) revert SyntraFactory__InvalidAmplification();

        (address token0, address token1) = tokenA < tokenB
            ? (tokenA, tokenB)
            : (tokenB, tokenA);

        if (token0 == address(0)) revert AccessControlled__ZeroAddress();
        if (!tokenWhitelist[token0] || !tokenWhitelist[token1]) revert SyntraFactory__TokenNotWhitelisted();
        if (getPool[token0][token1][stable] != address(0)) revert SyntraFactory__PoolExists();

        if (stable) {
            pool = address(new SyntraStablePool(token0, token1, configRegistry, feeVault, amplification));
        } else {
            pool = address(new SyntraVolatilePool(token0, token1, configRegistry, feeVault));
        }

        getPool[token0][token1][stable] = pool;
        getPool[token1][token0][stable] = pool;
        allPools.push(pool);

        emit PoolCreated(token0, token1, stable, pool, allPools.length);
    }
}
