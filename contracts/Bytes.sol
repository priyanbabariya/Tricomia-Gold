// SPDX-License-Identifier: MIT

pragma solidity ^0.8.28;

contract Bytes {
    
    enum OrderType {
        INSTALLMENT,
        FULL_PAYMENT
    }

    event FundsDeposited(
        string id,
        uint256 amount
    );

    event PaymentReleased(
        string id,
        uint256 sellerAmount,
        uint256 royaltyAmount
    );

    enum MilestoneStatus {
        INIT,       // Milestone created but not funded
        FUNDED,     // Buyer has deposited funds
        RELEASED,   // Admin released to seller
        PAID        // Funds fully distributed
    }

    event MilestoneAdjusted(
        string indexed id,
        uint256 newAmount,
        uint256 refundAmount
    );




    struct MilestoneData {
        string id;
        string name;
        uint256 totalAmount;
        uint256 sellerAmount;
        uint256 royaltyAmount;
        MilestoneStatus status;
        bool fundsReleased;
    }

    enum OrderMode {
        SINGLE,
        RECURRING
    }
    event WithdrawPaused(bool paused);


    event FullPaymentMade(uint256 _orderId, address indexed buyer, uint256 amount);
    event MilestonesInitialized(MilestoneData[] milestones);
    event OrderCancelled(address indexed initiator, uint256 refundAmount);
    
    constructor() {}

    function encodeInitializeDataEn(
        address _tokenAddress,
        address _defaultAdminAddress,
        address _adminAddress,
        address _buyerAddress,
        address _sellerAddress,
        address _royaltyReceiver,
        OrderType _orderType,
        uint256 _totalMilestones,
        uint256 _recrringAmount,
        OrderMode _orderMode,
        string memory _contractId
    ) public  pure returns (bytes memory) {
        return
            abi.encodeWithSignature(
                "initialize(address,address,address,address,address,address,uint8,uint256,uint256,uint8,string)",
                _tokenAddress,
                _defaultAdminAddress,
                _adminAddress,
                _buyerAddress,
                _sellerAddress,
                _royaltyReceiver,
                _orderType,
                _totalMilestones,
                _recrringAmount,
                _orderMode,
                _contractId
            );
    }

    function encodeOrderId(
        uint256 _orderId
    ) public  pure returns(bytes memory) {
         return
            abi.encodeWithSignature(
                "initialize(uint256)",
                _orderId
            );
    }

    function eventFire(string memory _id , uint256 _amount , uint256 _royaltyAmount , MilestoneData[] calldata milestonesData , uint256 duration) public {
        emit FundsDeposited(_id , _amount);
        emit PaymentReleased(_id , _amount , _royaltyAmount);
        emit MilestonesInitialized(milestonesData);
        emit OrderCancelled(msg.sender, _amount);
    }
    
}
// token address = 0x00000000000000000000000000000000006129Aa
// user address = 0xE3BE13F183c59766C48d63963C9D169C12016821
// 0x1C7De4b29367dCA09d00F30D6de79484C0967fd3
// 0x1bA6f98FeC5925A58e3CD8a8466BEBf4505D9181
// 0xedBB1ca003c81Bc3B4C3A3d2a91473534537D149 
// 0xedBB1ca003c81Bc3B4C3A3d2a91473534537D149


// 0xf7cd357400000000000000000000000000000000000000000000000000000000006126af0000000000000000000000005b38da6a701c568545dcfcb03fcb875f56beddc40000000000000000000000005b38da6a701c568545dcfcb03fcb875f56beddc40000000000000000000000005b38da6a701c568545dcfcb03fcb875f56beddc40000000000000000000000005b38da6a701c568545dcfcb03fcb875f56beddc40000000000000000000000005b38da6a701c568545dcfcb03fcb875f56beddc400000000000000000000000000000000000000000000000000000000000000010000000000000000000000000000000000000000000000000000000000000004