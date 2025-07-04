// SPDX-License-Identifier: MIT 

pragma solidity ^0.8.28;

import "./Enum.sol";

contract MilestoneContrect {

    MileStone public installmentMileStoneStutes;
    MileStone public sellerPaymentMilesSoneStutes;

    event ChangeMilStoneStutes (
        MileStone stutes
    );

    event ChangeSellerPaymentStutes (
        MileStone stutes
    );

    constructor() {
        
    }

    function initMilStone(OrderType _orderType) public {
        if(_orderType == OrderType.SCHEDULED) {
            installmentMileStoneStutes = MileStone.ORDER_CONFIRM_EXPORT_COA;
        }

        emit ChangeMilStoneStutes(installmentMileStoneStutes);
    }   

    function changeMilStoneStutesOfInstallMent(MileStone _stutes) public {

        installmentMileStoneStutes = _stutes;
        emit ChangeMilStoneStutes(installmentMileStoneStutes);
    }

    function getInstallMentPaymentMileStone() public view returns(MileStone) {
        return installmentMileStoneStutes;
    }

    function changeMilStoneStutesOfSellerPayment(MileStone _stutes) public {

        sellerPaymentMilesSoneStutes = _stutes;

        emit ChangeSellerPaymentStutes(_stutes);        
    }

    function getSellerPaymentStutes() public view returns(MileStone) {
        return sellerPaymentMilesSoneStutes;
    }

    function createMileStone() public {

    }
}
