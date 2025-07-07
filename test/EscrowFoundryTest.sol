// SPDX-License-Identifier: MIT

pragma solidity ^0.8.28;

import {Test, console} from "forge-std/Test.sol";
import {Escrow} from "../src/Escrow.sol";
import {MyToken} from "../src/MyToken.sol";
import "../src/Enum.sol";

// this code is foundy testcases;

contract EscrowTest is Test {
    MyToken public myToken;
    MyToken public myToken2;
    Escrow public escrow;
    // address public admin;
    // address public buyer;
    // address public seller;
    // uint256 public orderValue;
    // OrderType public orderType;

    function setUp() public {
        myToken = new MyToken();
        myToken2 = new MyToken();
        escrow = new Escrow();
        // admin = _admin;
        // buyer = _buyer;
        // seller = _seller;
        // orderValue = _orderValue;
        // orderType = _orderType;
    }

    function testEscrowFullPay(
        address _admin,
        address _buyer,
        address _seller,
        uint256 _orderValue
    ) public {
        vm.assume(_admin != address(0));
        vm.assume(_buyer != address(0));
        vm.assume(_seller != address(0));
        vm.assume(_orderValue > 0 && _orderValue <= 1e17);

        escrow.initialize(
            address(myToken),
            address(myToken2),
            _admin,
            _buyer,
            _seller,
            _orderValue,
            OrderType.ESCROW
        );

        vm.startPrank(_buyer);
        myToken.mintToken(_orderValue);
        myToken.approve(address(escrow), _orderValue);
        escrow.escrowFullPay(address(myToken));
        Escrow.ReturnValue memory returnValue = escrow.returnValue();

        assert(returnValue.orderType == OrderType.ESCROW);
        assert(returnValue.mileStonSetStutes == MileStoneSetStutes.MileStoneNotSet);
        assert(returnValue.orderStures == OrderStutes.CLOSED_FOR_BUYER);
        assert(returnValue.buyerInstallmentMileStone == MileStone.FULL_PAYMENT);
        vm.stopPrank();
    }

    // function
}
