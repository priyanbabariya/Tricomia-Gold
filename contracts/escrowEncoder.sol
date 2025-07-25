// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

contract EscrowEncoder {
    /**
     * @dev Encodes initialization data for the Escrow contract
     * @param _paymentToken Address of the ERC20 token used for payments
     * @param _admin Address of the admin/owner
     * @param _buyer Address of the buyer
     * @param _seller Address of the seller
     * @param _royaltyReceiver Address to receive royalty payments
     * @param _orderType Type of order (0 for INSTALLMENT, 1 for FULL_PAYMENT)
     * @param totalNumberOfMilestones Maximum number of milestones allowed
     * @param milestonesData Array of initial milestone data (each containing id, name, totalAmount, sellerAmount, royaltyAmount)
     * @return bytes Encoded initialization data
     */
    function encodeInitializeData(
        address _paymentToken,
        address _admin,
        address _buyer,
        address _seller,
        address _royaltyReceiver,
        uint8 _orderType, // 0 = INSTALLMENT, 1 = FULL_PAYMENT
        uint256 totalNumberOfMilestones,
        MilestoneData[] memory milestonesData
    ) external pure returns (bytes memory) {
        return abi.encodeWithSignature(
            "initialize(address,address,address,address,address,uint8,uint256,(string,string,uint256,uint256,uint256)[])",
            _paymentToken,
            _admin,
            _buyer,
            _seller,
            _royaltyReceiver,
            _orderType,
            totalNumberOfMilestones,
            milestonesData
        );
    }

    /**
     * @dev Struct representing milestone data
     */
    struct MilestoneData {
        string id;
        string name;
        uint256 totalAmount;
        uint256 sellerAmount;
        uint256 royaltyAmount;
    }

    /**
     * @dev Encodes individual milestone data
     * @param id Unique identifier for the milestone
     * @param name Human-readable name
     * @param totalAmount Total payment amount
     * @param sellerAmount Amount going to seller
     * @param royaltyAmount Amount going to royalty receiver
     * @return bytes Encoded milestone data
     */
    function encodeMilestoneData(
        string memory id,
        string memory name,
        uint256 totalAmount,
        uint256 sellerAmount,
        uint256 royaltyAmount
    ) public pure returns (bytes memory) {
        return abi.encode(id, name, totalAmount, sellerAmount, royaltyAmount);
    }
}