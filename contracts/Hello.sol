// SPDX-License-Identifier: MIT

pragma solidity ^0.8.28;

contract Hello {
    enum MilestoneStatus {
        INIT, // Milestone created but not funded
        FUNDED, // Buyer has deposited funds
        RELEASED, // Admin released to seller
        PAID // Funds fully distributed
    }

    struct MilestoneData {
        string id;
        string name;
        uint256 orderAmount;
        uint256 totalAmount;
        uint256 sellerAmount;
        uint256 royaltyAmount;
        uint256 discountAmount;
        MilestoneStatus status;
        bool fundsReleased;
    }

    event FundsDeposited(string id, uint256 amount);
    event PaymentReleased(
        string id,
        uint256 sellerAmount,
        uint256 royaltyAmount
    );
    event OrderCancelled(address indexed initiator, uint256 refundAmount);
    event DisputeRaised(address indexed party, uint256 duration);
    event DisputeResolved(address indexed resolver, bool buyerFavored);
    event WithdrawPaused(bool paused);
    event FullPaymentMade(string id, address indexed buyer, uint256 amount);
    event MilestoneAdjusted(string id, uint256 newAmount, uint256 refundAmount);
    event MilestonesInitialized(MilestoneData[] milestones);

    constructor() {}

    function eventFire(string memory _id, uint256 _amount) public {
        emit FundsDeposited(_id, _amount);
    }

    function milestoneInit(MilestoneData[] memory _milestone) public {
        emit MilestonesInitialized(_milestone);
    }

    function paymentRelsed(
        string memory id,
        uint256 sellerAmount,
        uint256 royaltyAmount
    ) public {
        emit PaymentReleased(id, sellerAmount, royaltyAmount);
    }

    function orderCanceled() public {
        emit OrderCancelled(address(this), 100);
    }

    function fullPaymentMade(
        string memory id,
        address buyer,
        uint256 amount
    ) public {
        emit FullPaymentMade(id, buyer, amount);
    }

    function mileStoneAdjust(
        string memory id,
        uint256 newAmount,
        uint256 refundAmount
    ) public {
        emit MilestoneAdjusted(id, newAmount, refundAmount);
    }
}
