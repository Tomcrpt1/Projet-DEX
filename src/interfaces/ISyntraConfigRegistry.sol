// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

interface ISyntraConfigRegistry {
    function feeConfig() external view returns (uint256 swapFeeBps, uint256 protocolShareBps, address feeRecipient);

    function blocklisted(address account) external view returns (bool);
}
