// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {Test} from "forge-std/Test.sol";
import {SyntraLPToken} from "../../src/tokens/SyntraLPToken.sol";

contract SyntraLPTokenTest is Test {
    SyntraLPToken internal token;
    address internal owner = address(this);
    address internal user = address(0xBEEF);

    function setUp() external {
        token = new SyntraLPToken("Syntra LP", "sLP", 18, owner);
    }

    function testMintAndBurn() external {
        vm.prank(owner);
        token.mint(user, 1 ether);
        assertEq(token.balanceOf(user), 1 ether);
        assertEq(token.totalSupply(), 1 ether);

        vm.prank(owner);
        token.burn(user, 0.4 ether);
        assertEq(token.balanceOf(user), 0.6 ether);
        assertEq(token.totalSupply(), 0.6 ether);
    }

    function testTransferAndAllowance() external {
        vm.prank(owner);
        token.mint(owner, 2 ether);

        token.approve(user, 1 ether);
        vm.prank(user);
        token.transferFrom(owner, user, 0.75 ether);

        assertEq(token.balanceOf(user), 0.75 ether);
        assertEq(token.allowance(owner, user), 0.25 ether);
    }

    function testPermit() external {
        uint256 privateKey = 0xA11CE;
        address signer = vm.addr(privateKey);

        vm.prank(owner);
        token.mint(signer, 5 ether);

        uint256 nonce = token.nonces(signer);
        uint256 deadline = block.timestamp + 1 days;
        bytes32 digest = keccak256(
            abi.encodePacked(
                "\x19\x01",
                token.DOMAIN_SEPARATOR(),
                keccak256(
                    abi.encode(
                        token.PERMIT_TYPEHASH(),
                        signer,
                        user,
                        2 ether,
                        nonce,
                        deadline
                    )
                )
            )
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privateKey, digest);

        token.permit(signer, user, 2 ether, deadline, v, r, s);

        vm.prank(user);
        token.transferFrom(signer, user, 2 ether);

        assertEq(token.balanceOf(user), 2 ether);
        assertEq(token.allowance(signer, user), 0);
        assertEq(token.nonces(signer), nonce + 1);
    }
}
