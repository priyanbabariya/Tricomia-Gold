// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./MilestoneStorage.sol";
import "./EscrowEnums.sol";

/**
 * @title Milestone Internal Functions
 * @dev Contains internal functions for milestone management
 * @notice These functions are only callable by the main Escrow contract
 */
contract MilestoneInternal is MilestoneStorage {
    event MilestoneCreated(
        string indexed id,
        string name,
        uint256 totalAmount,
        uint256 sellerAmount,
        uint256 royaltyAmount
    );

    event StatusChanged(
        string indexed id,
        EscrowEnums.MilestoneStatus newStatus
    );
    event FundsReleased(
        string indexed id,
        uint256 sellerAmount,
        uint256 royaltyAmount
    );
    event AmountAdjusted(string indexed id, uint256 newTotalAmount);

    /**
     * @dev Internal function to create a new milestone
     */
    function _createMilestone(
        string memory id,
        string memory name,
        uint256 orderAmount,
        uint256 totalAmount,
        uint256 sellerAmount,
        uint256 royaltyAmount,
        uint256 discountAmount,
        uint256 recurringAmount
    ) internal virtual {
        require(bytes(id).length > 0, "Empty ID");
        require(bytes(name).length > 0, "Empty name");
        require(_milestoneIndex[id] == 0, "Duplicate ID");
        uint256 buyerRoyalty = royaltyAmount / 2;
        require(
            orderAmount + buyerRoyalty - discountAmount + recurringAmount == totalAmount,
            "Amounts mismatch"
        );
        require(_milestones.length < _maxMilestones, "Max milestones reached"); // New check

        _milestones.push(
            MilestoneData({
                id: id,
                name: name,
                orderAmount: orderAmount,
                totalAmount: totalAmount,
                sellerAmount: sellerAmount,
                royaltyAmount: royaltyAmount,
                discountAmount: discountAmount,
                recurringAmount: recurringAmount,
                status: EscrowEnums.MilestoneStatus.INIT,
                fundsReleased: false
            })
        );
        _milestoneIndex[id] = _milestones.length;
        emit MilestoneCreated(
            id,
            name,
            totalAmount,
            sellerAmount,
            royaltyAmount
        );
    }

    /**
     * @dev Internal function to update milestone status
     */
    function _updateStatus(
        string memory id,
        EscrowEnums.MilestoneStatus newStatus
    ) internal {
        uint256 idx = _milestoneIndex[id] - 1;
        require(
            uint256(newStatus) > uint256(_milestones[idx].status),
            "Status cannot be reversed"
        );
        _milestones[idx].status = newStatus;
        emit StatusChanged(id, newStatus);
    }

    /**
     * @dev Internal function to mark funds as released
     */
    function _markFundsReleased(string memory id) internal {
        uint256 idx = _milestoneIndex[id] - 1;
        MilestoneData storage m = _milestones[idx];
        require(
            m.status == EscrowEnums.MilestoneStatus.RELEASED,
            "Not released"
        );
        require(!m.fundsReleased, "Already released");
        m.fundsReleased = true;
        emit FundsReleased(id, m.sellerAmount, m.royaltyAmount);
    }

    /**
     * @dev Internal function to update milestone amount
     */
    function _updateAmount(
        string memory id,
        uint256 newTotalAmount,
        EscrowEnums.OrderStatus _orderStatus
    ) internal {
        uint256 idx = _milestoneIndex[id] - 1;
        MilestoneData storage m = _milestones[idx];
        require(
            m.status == EscrowEnums.MilestoneStatus.FUNDED ||
                _orderStatus == EscrowEnums.OrderStatus.CLOSED_FOR_BUYER,
            "Can only adjust funded milestones"
        );
        require(newTotalAmount < m.totalAmount, "Can only decrease amount");

        uint256 royaltyPercentage = (m.royaltyAmount * 10000) / m.totalAmount; // Basis points
        m.totalAmount = newTotalAmount;
        m.royaltyAmount = (newTotalAmount * royaltyPercentage) / 10000;
        m.sellerAmount = newTotalAmount - m.royaltyAmount;

        emit AmountAdjusted(id, newTotalAmount);
    }

    /**
     * @dev Internal view function to get milestone by ID
     */
    function _getMilestone(
        string memory id
    ) internal view returns (MilestoneData memory) {
        require(_milestoneIndex[id] != 0, "Milestone not found");
        return _milestones[_milestoneIndex[id] - 1];
    }

    /**
     * @dev Internal view function to get all milestones
     */
    function _getAllMilestones()
        internal
        view
        returns (MilestoneData[] memory)
    {
        return _milestones;
    }

    /**
     * @dev Internal view function to check if all milestones are completed
     */
    function _allMilestonesCompleted() internal view returns (bool) {
        for (uint256 i = 0; i < _milestones.length; i++) {
            if (_milestones[i].status != EscrowEnums.MilestoneStatus.RELEASED) {
                return false;
            }
        }
        return true;
    }
}
