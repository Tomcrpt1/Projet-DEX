// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

/// @title AccessControlled
/// @notice Minimal ownership + operator pattern for Syntra contracts.
abstract contract AccessControlled {
    error AccessControlled__ZeroAddress();
    error AccessControlled__NotOwner();
    error AccessControlled__NotAuthorized();

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event OperatorUpdated(address indexed operator, bool isAuthorized);

    address public owner;
    mapping(address => bool) public operators;

    modifier onlyOwner() {
        if (msg.sender != owner) revert AccessControlled__NotOwner();
        _;
    }

    modifier onlyAuthorized() {
        if (msg.sender != owner && !operators[msg.sender]) revert AccessControlled__NotAuthorized();
        _;
    }

    constructor(address initialOwner) {
        if (initialOwner == address(0)) revert AccessControlled__ZeroAddress();
        owner = initialOwner;
        emit OwnershipTransferred(address(0), initialOwner);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert AccessControlled__ZeroAddress();
        address oldOwner = owner;
        owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }

    function setOperator(address operator, bool isAuthorized) external onlyOwner {
        if (operator == address(0)) revert AccessControlled__ZeroAddress();
        operators[operator] = isAuthorized;
        emit OperatorUpdated(operator, isAuthorized);
    }
}
