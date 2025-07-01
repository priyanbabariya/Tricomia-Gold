// SPDX-License-Identifier: MIT

pragma solidity ^0.8.26;

import "@openzeppelin/contracts/proxy/Clones.sol";

contract FactoryContrect {

    address public implementation;
    address[] public allClones;

    constructor(address _implementation) {
        implementation = _implementation;
    }  

    function createContrect() external returns(address) {
        address contrectClone = Clones.clone(implementation);

    }

}