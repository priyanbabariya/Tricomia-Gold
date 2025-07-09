// SPDX-License-Identifier: MIT

pragma solidity ^0.8.28;

import {Test, console} from "forge-std/Test.sol";
import {Escrow} from "../src/Escrow.sol";
import {MyToken} from "../src/MyToken.sol";
import "../src/Enum.sol";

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
        address _royaltyAddress,
        uint256 _orderValue,
        uint256 _negotiateAmount
    ) public {
        vm.assume(_admin != address(0));
        vm.assume(_buyer != address(0));
        vm.assume(_seller != address(0));
        vm.assume(_royaltyAddress != address(0));
        vm.assume(_orderValue > 100000000 && _orderValue <= 1e17);
        vm.assume(_negotiateAmount < ((_orderValue * 30) / 100));

        escrow.initialize(
            address(myToken),
            _admin,
            _buyer,
            _seller,
            _royaltyAddress,
            _orderValue,
            OrderType.ESCROW,
            20,
            40,
            10,
            30
        );

        vm.startPrank(_admin);
        escrow.initPaymentForEscrow();
        vm.stopPrank();

        vm.startPrank(_buyer);
        myToken.mintToken(_orderValue + ((_orderValue * 3) / 100));
        myToken.approve(
            address(escrow),
            _orderValue + ((_orderValue * 3) / 100)
        );
        escrow.escrowFullPay();
        Escrow.ReturnValue memory returnValue = escrow.returnValue();

        assert(returnValue.orderType == OrderType.ESCROW);
        assert(returnValue.orderStures == OrderStutes.CLOSED_FOR_BUYER);
        assert(returnValue.buyerInstallmentMileStone == MileStone.FULL_PAYMENT);

        myToken.mintToken(_orderValue);
        myToken.approve(address(escrow), _orderValue);

        vm.expectRevert("Unable to prosess due to mismatch of Order Stutes");
        escrow.escrowFullPay();

        vm.expectRevert("unable to prosse due to mismatch of Oredr Type");
        escrow.escrowScheduledPay(0);

        vm.stopPrank();

        vm.startPrank(_admin);

        vm.expectRevert("unable to call due to order stutes mismatch");
        escrow.initPaymentForEscrow();
        vm.stopPrank();

        vm.startPrank(_seller);
        vm.expectRevert("only admin or seller can call this function");
        escrow.relesePayToSeller(0);
        vm.stopPrank();

        vm.startPrank(address(escrow));
        myToken.approve(
            address(escrow),
            _orderValue + ((_orderValue * 30) / 100)
        );
        vm.stopPrank();

        vm.startPrank(_admin);
        uint256 value1 = (_orderValue * 20) / 100;
        uint256 value2 = (_orderValue * 40) / 100;
        uint256 value3 = (_orderValue * 10) / 100;
        uint256 value4 = (_orderValue * 30) / 100;

        escrow.relesePayToSeller(0);
        escrow.relesePayToSeller(1);
        escrow.relesePayToSeller(2);
        escrow.relesePayToSeller(3);

        uint256 sellerBalance = myToken.balanceOf(_seller);
        uint256 royaltyAccountBalance = myToken.balanceOf(_royaltyAddress);

        console.log(sellerBalance);
        console.log((_orderValue * 15) / 1000 + ((_orderValue * 15) / 1000));

        console.log(royaltyAccountBalance);
        assert(
            (value1 * 985) /
                1000 +
                (value2 * 985) /
                1000 +
                (value3 * 985) /
                1000 +
                (value4 * 985) /
                1000 ==
                sellerBalance
        );

        vm.expectRevert("Order is Closed");
        escrow.negotiateLastMileStone(_negotiateAmount);

        vm.stopPrank();
    }

    function testMilestoneMec(
        address _admin,
        address _buyer,
        address _seller,
        address _royaltyAddress,
        uint8 _mileStone1,
        uint8 _mileStone2
    ) public {
        vm.assume(_admin != address(0));
        vm.assume(_buyer != address(0));
        vm.assume(_seller != address(0));
        vm.assume(_royaltyAddress != address(0));
        vm.assume(_mileStone1 > 1);
        vm.assume(_mileStone2 > 1);

        escrow.initialize(
            address(myToken),
            _admin,
            _buyer,
            _seller,
            _royaltyAddress,
            100,
            OrderType.SCHEDULED,
            20,
            40,
            10,
            30
        );

        vm.startPrank(_admin);
        vm.expectRevert("Invalid MileStone Id");
        escrow.initInstallmentForSchdeule(_mileStone1);
        escrow.initInstallmentForSchdeule(0);
        vm.expectRevert("Invalid MileStone Id");
        escrow.initInstallmentForSchdeule(_mileStone2);
        vm.stopPrank();

        vm.startPrank(_buyer);
        myToken.mintToken(500);
        myToken.approve(address(escrow), 500);

        vm.expectRevert();
        escrow.escrowScheduledPay(_mileStone1);

        myToken.mintToken(100);
        myToken.approve(address(escrow), 100);

        escrow.escrowScheduledPay(0);

        vm.expectRevert();
        escrow.escrowScheduledPay(_mileStone2);
        vm.stopPrank();
    }

    function checkZeroAddress(
        address _admin,
        address _buyer,
        address _seller,
        address _royaltyAddress,
        uint256 _orderValue
    ) public {
        vm.expectRevert();
        escrow.initialize(
            address(myToken),
            _admin,
            _buyer,
            _seller,
            _royaltyAddress,
            _orderValue,
            OrderType.SCHEDULED,
            20,
            40,
            10,
            30
        );
    }

    function testSedulePayment(
        address _admin,
        address _buyer,
        address _seller,
        address _royaltyAddress,
        uint256 _orderValue,
        uint256 _negotiateAmount
    ) public {
        vm.assume(_admin != address(0));
        vm.assume(_buyer != address(0));
        vm.assume(_seller != address(0));
        vm.assume(_royaltyAddress != address(0));
        vm.assume(_orderValue > 100000000 && _orderValue <= 1e17);
        vm.assume(_negotiateAmount < ((_orderValue * 30) / 100));

        escrow.initialize(
            address(myToken),
            _admin,
            _buyer,
            _seller,
            _royaltyAddress,
            _orderValue,
            OrderType.SCHEDULED,
            20,
            40,
            10,
            30
        );

        vm.startPrank(_admin);
        escrow.initInstallmentForSchdeule(0);
        vm.stopPrank();

        vm.startPrank(_buyer);
        myToken.mintToken(_orderValue + (_orderValue * 3) / 100);
        myToken.approve(address(escrow), _orderValue + (_orderValue * 3) / 100);

        escrow.escrowScheduledPay(0);
        vm.stopPrank();

        vm.startPrank(_admin);
        escrow.initInstallmentForSchdeule(1);
        vm.stopPrank();

        vm.startPrank(_buyer);
        escrow.escrowScheduledPay(1);
        vm.stopPrank();

        vm.startPrank(_admin);
        escrow.initInstallmentForSchdeule(2);
        vm.stopPrank();

        vm.startPrank(_buyer);
        escrow.escrowScheduledPay(2);
        vm.stopPrank();

        vm.startPrank(_admin);
        escrow.initInstallmentForSchdeule(3);
        vm.stopPrank();

        vm.startPrank(_buyer);
        escrow.escrowScheduledPay(3);
        vm.stopPrank();

        Escrow.ReturnValue memory returnValue = escrow.returnValue();

        uint256 value1 = (_orderValue * 20) / 100;
        uint256 value2 = (_orderValue * 40) / 100;
        uint256 value3 = (_orderValue * 10) / 100;
        uint256 value4 = (_orderValue * 30) / 100;

        uint256 sellerAccountBalnaceValue = (value1 * 985) /
            1000 +
            (value2 * 985) /
            1000 +
            (value3 * 985) /
            1000 +
            (value4 * 985) /
            1000;

        uint256 sellerAccountBalance = myToken.balanceOf(_seller);

        console.log(sellerAccountBalance);
        console.log(sellerAccountBalnaceValue);

        console.log(returnValue.mileStoneDetails4.isCheckedForBuyer);
        assert(returnValue.mileStoneDetails4.isInited == true);
        assert(returnValue.mileStoneDetails4.isCheckedForBuyer == true);
        assert(returnValue.mileStoneDetails4.isCheckedForSeller == false);
        assert(
            returnValue.buyerInstallmentMileStone ==
                MileStone.DELIVERY_CONFIRM_IMPORT_COA
        );
        assert(returnValue.orderStures == OrderStutes.CLOSED_FOR_BUYER);

        // vm.startPrank(escrow);
        // myToken.approve(address(escrow) , _orderValue);
        // vm.stopPrank();

        // vm.startPrank(_admin);
        // escrow.relesePayToSeller(0);
        // escrow.relesePayToSeller(1);
        // escrow.relesePayToSeller(2);
        // escrow.relesePayToSeller(3);
        // vm.stopPrank();
    }

    // function
}

// 100
