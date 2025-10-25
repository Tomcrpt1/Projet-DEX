// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

interface ISyntraFeeVault {
    function notifyFeeReceived(address token, uint256 amount) external;
}
