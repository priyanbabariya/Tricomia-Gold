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
        uint8 _orderConfirmExportCoa,
        uint8 _logisticsPickupVerify,
        uint8 _customsClearance,
        uint256 _negotiateAmount,
        uint8 _milestoneId1,
        uint8 _milestoneId2
    ) public {
        vm.assume(_admin != address(0));
        vm.assume(_buyer != address(0));
        vm.assume(_seller != address(0));
        vm.assume(_orderValue > 0 && _orderValue <= 1e17);
        // vm.assume(_orderConfirmExportCoa > 0 && _orderConfirmExportCoa < 25);
        // vm.assume(_logisticsPickupVerify > 0 && _logisticsPickupVerify < 25);
        // vm.assume(_customsClearance > 0 && _customsClearance < 25);
        uint256(bound(_orderConfirmExportCoa, 1, 25));
        uint256(bound(_logisticsPickupVerify, 1, 25));
        uint256(bound(_customsClearance, 1, 25));
        vm.assume(_milestoneId1 < 4 && _milestoneId1 > 1 && _milestoneId2 < 4 && _milestoneId2 > 1);

        uint8 _deliveryConfirmImportCoa = 100 - (_orderConfirmExportCoa + _logisticsPickupVerify + _customsClearance);

        escrow.initialize(
            address(myToken),
            _admin,
            _buyer,
            _seller,
            _royaltyAddress,
            _orderValue,
            OrderType.ESCROW,
            _orderConfirmExportCoa,
            _logisticsPickupVerify,
            _customsClearance,
            _deliveryConfirmImportCoa
        );

        vm.startPrank(_buyer);
        myToken.mintToken(_orderValue);
        myToken.approve(address(escrow), _orderValue);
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

        vm.startPrank(_seller);
        vm.expectRevert("only admin or seller can call this function");
        escrow.relesePayToSeller(0);
        vm.stopPrank();

        uint256 value = (_orderValue * _orderConfirmExportCoa) / 100;

        vm.startPrank(address(escrow));
        myToken.approve(address(escrow) , _orderValue);
        vm.stopPrank();

        vm.startPrank(_admin);
        assert(returnValue.orderStures == OrderStutes.CLOSED_FOR_BUYER);
        escrow.createMileStone(
            _orderConfirmExportCoa,
            _logisticsPickupVerify,
            _customsClearance,
            _deliveryConfirmImportCoa
        );

        vm.expectRevert("Invalid mileStone");
        escrow.relesePayToSeller(_milestoneId1);

        escrow.relesePayToSeller(0);
        vm.expectRevert("Invalid mileStone");
        escrow.relesePayToSeller(0);

        vm.expectRevert("Invalid mileStone");
        escrow.relesePayToSeller(_milestoneId2);

        vm.expectRevert("Order is Full pay no milestone needed");

        escrow.negotiateLastMileStone(_negotiateAmount);
        vm.stopPrank();
    }

    // function
}
