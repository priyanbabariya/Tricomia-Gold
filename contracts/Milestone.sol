// SPDX-License-Identifier: MIT 

pragma solidity ^0.8.28;

import "./Enum.sol";

contract Milestone {

    InstallmentMileStone public installmentMileStoneStutes;
    SellerPaymentMileStoneStutes public sellerPaymentMilesSoneStutes;

    event ChangeMilStoneStutes (
        InstallmentMileStone stutes
    );

    event ChangeSellerPaymentStutes (
        SellerPaymentMileStoneStutes stutes
    );

    constructor() {

    }

    function initMilStone(OrderType _orderType) public {
        if(_orderType == OrderType.SCHEDULED) {
            installmentMileStoneStutes = InstallmentMileStone.ORDER_CONFIRM_EXPORT_COA;
        }else if(_orderType == OrderType.ESCROW) {
            installmentMileStoneStutes = InstallmentMileStone.FULL_PAYMENT;
        }

        emit ChangeMilStoneStutes(installmentMileStoneStutes);
    }   

    function changeMilStoneStutesOfInstallMent(InstallmentMileStone _stutes) public {
        require(_stutes != InstallmentMileStone.FULL_PAYMENT || installmentMileStoneStutes == InstallmentMileStone.LOGISTICS_PICKUP_VERIFY && _stutes != InstallmentMileStone.ORDER_CONFIRM_EXPORT_COA || installmentMileStoneStutes == InstallmentMileStone.CUSTOMS_CLEARANCE && installmentMileStoneStutes != InstallmentMileStone.LOGISTICS_PICKUP_VERIFY && installmentMileStoneStutes != InstallmentMileStone.ORDER_CONFIRM_EXPORT_COA || installmentMileStoneStutes == InstallmentMileStone.DELIVERY_CONFIRM_IMPORT_COA && _stutes !=  InstallmentMileStone.CUSTOMS_CLEARANCE && _stutes != InstallmentMileStone.LOGISTICS_PICKUP_VERIFY && _stutes != InstallmentMileStone.ORDER_CONFIRM_EXPORT_COA  , "Invalid Milestone" );

        installmentMileStoneStutes = _stutes;
        emit ChangeMilStoneStutes(installmentMileStoneStutes);
    }

    function getInstallMentPaymentMileStone() public view returns(InstallmentMileStone) {
        return installmentMileStoneStutes;
    }

    function changeMilStoneStutesOfSellerPayment(SellerPaymentMileStoneStutes _stutes) public {
         require(sellerPaymentMilesSoneStutes == SellerPaymentMileStoneStutes.ORDER_CONFIRM_EXPORT_COA && _stutes != SellerPaymentMileStoneStutes.ORDER_CONFIRM_EXPORT_COA || sellerPaymentMilesSoneStutes == SellerPaymentMileStoneStutes.LOGISTICS_PICKUP_VERIFY && _stutes != SellerPaymentMileStoneStutes.ORDER_CONFIRM_EXPORT_COA || sellerPaymentMilesSoneStutes == SellerPaymentMileStoneStutes.CUSTOMS_CLEARANCE && sellerPaymentMilesSoneStutes != SellerPaymentMileStoneStutes.LOGISTICS_PICKUP_VERIFY && sellerPaymentMilesSoneStutes != SellerPaymentMileStoneStutes.ORDER_CONFIRM_EXPORT_COA || sellerPaymentMilesSoneStutes == SellerPaymentMileStoneStutes.DELIVERY_CONFIRM_IMPORT_COA && _stutes !=  SellerPaymentMileStoneStutes.CUSTOMS_CLEARANCE && _stutes != SellerPaymentMileStoneStutes.LOGISTICS_PICKUP_VERIFY && _stutes != SellerPaymentMileStoneStutes.ORDER_CONFIRM_EXPORT_COA  , "Invalid Milestone" );

        sellerPaymentMilesSoneStutes = _stutes;

        emit ChangeSellerPaymentStutes(_stutes);        
    }

    function getSellerPaymentStutes() public view returns(SellerPaymentMileStoneStutes) {
        return sellerPaymentMilesSoneStutes;
    }
}
