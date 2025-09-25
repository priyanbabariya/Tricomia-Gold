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
     * @param totalNumberOfMilestones Total number of milestones
     * @return bytes Encoded initialization data
     */
    function encodeInitializeData(
        address _paymentToken,
        address _admin,
        address _defaultAdmin,
        address _buyer,
        address _seller,
        address _royaltyReceiver,
        uint8 _orderType,
        uint256 totalNumberOfMilestones
    ) external pure returns (bytes memory) {
        return
            abi.encodeWithSelector(
                bytes4(
                    keccak256(
                        "initialize(address,address,address,address,address,address,uint8,uint256)"
                    )
                ),
                _paymentToken,
                _admin,
                _defaultAdmin,
                _buyer,
                _seller,
                _royaltyReceiver,
                _orderType,
                totalNumberOfMilestones
            );
    }
}

//0xC1f7D837Bd0E58d5A67af1c177F4e2Fa9891070D
