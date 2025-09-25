// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract MyToken is ERC20 {
    uint256 constant INITIAL_SUPPLY = 1000000000000000000000000; // 100,000 USDC (100000 * 10^6)

    constructor() ERC20("USDCToken", "USDC") {
        // _mint(msg.sender, INITIAL_SUPPLY);
    }

    function decimals() public pure override returns (uint8) {
        return 6;
    }

    function mintToken(uint256 _value) public {
        _mint(msg.sender, _value);
    }
}
