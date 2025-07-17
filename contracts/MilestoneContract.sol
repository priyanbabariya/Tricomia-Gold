// SPDX-License-Identifier: MIT

pragma solidity ^0.8.28;

import "./Enum.sol";

contract MilestoneContract {
    MileStone public installmentMileStoneStatus;
    MileStone public sellerPaymentMilestoneStatus;

    event ChangeMilestoneStatus(MileStone status);
    event ChangeSellerPaymentStatus(MileStone status);

    function initMilestone(OrderType _orderType) public {
        if (_orderType == OrderType.SCHEDULED) {
            installmentMileStoneStatus = MileStone.ORDER_CONFIRM_EXPORT_COA;
        }
        emit ChangeMilestoneStatus(installmentMileStoneStatus);
    }

    function updateInstallmentMilestone(MileStone _status) public {
        installmentMileStoneStatus = _status;
        emit ChangeMilestoneStatus(_status);
    }

    function getInstallmentMilestone() public view returns (MileStone) {
        return installmentMileStoneStatus;
    }

    function updateSellerPaymentMilestone(MileStone _status) public {
        sellerPaymentMilestoneStatus = _status;
        emit ChangeSellerPaymentStatus(_status);
    }

    function getSellerPaymentStatus() public view returns (MileStone) {
        return sellerPaymentMilestoneStatus;
    }
}