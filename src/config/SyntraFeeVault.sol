// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {AccessControlled} from "../utils/AccessControlled.sol";
import {IERC20} from "../interfaces/IERC20.sol";

/// @title SyntraFeeVault
/// @notice Accumulates protocol fee shares for later withdrawal by the Syntra treasury multisig.
contract SyntraFeeVault is AccessControlled {
    error SyntraFeeVault__ZeroAmount();
    error SyntraFeeVault__InsufficientBalance();

    event FeeRecorded(address indexed token, uint256 amount, address indexed caller);
    event FeesWithdrawn(address indexed token, uint256 amount, address indexed recipient);
    event AccountingSynced(address indexed token, uint256 newAmount, address indexed caller);

    mapping(address => uint256) public accruedByToken;

    constructor(address owner_) AccessControlled(owner_) {}

    /// @notice Records new protocol fees for `token`. Tokens must already be transferred to this contract.
    function notifyFeeReceived(address token, uint256 amount) external onlyAuthorized {
        if (amount == 0) revert SyntraFeeVault__ZeroAmount();
        if (token == address(0)) revert AccessControlled__ZeroAddress();
        accruedByToken[token] += amount;
        emit FeeRecorded(token, amount, msg.sender);
    }

    /// @notice Withdraws accumulated protocol fees to the provided recipient.
    function withdraw(address token, address recipient, uint256 amount) external onlyOwner {
        if (amount == 0) revert SyntraFeeVault__ZeroAmount();
        if (token == address(0) || recipient == address(0)) revert AccessControlled__ZeroAddress();
        uint256 accrued = accruedByToken[token];
        if (amount > accrued) revert SyntraFeeVault__InsufficientBalance();
        accruedByToken[token] = accrued - amount;
        bool success = IERC20(token).transfer(recipient, amount);
        require(success, "TRANSFER_FAILED");
        emit FeesWithdrawn(token, amount, recipient);
    }

    /// @notice Helper to reconcile storage with the actual ERC20 balance.
    /// @dev Allows the owner to manually set the accounting balance to match the token balance in case of drift.
    function syncAccounting(address token, uint256 newAccruedAmount) external onlyOwner {
        accruedByToken[token] = newAccruedAmount;
        emit AccountingSynced(token, newAccruedAmount, msg.sender);
    }
}
