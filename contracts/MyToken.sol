// SPDX-License-Identifier: MIT 

pragma solidity ^0.8.28;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract MyToken is ERC20 {

    uint256 constant INTIAL_MINT = 10000 * 10 ** 18;

    constructor () ERC20("My Token" , "MT") {
        _mint(msg.sender , INTIAL_MINT);
    }

    function mintToken(uint256 _amount) public {
        _mint(msg.sender , _amount);
    }
}