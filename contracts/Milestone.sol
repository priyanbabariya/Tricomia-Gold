// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./EscrowEnums.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title Milestone Manager
 * @dev Handles milestone creation and state management with integrated royalty tracking
 */
contract Milestone is Ownable {
    using EscrowEnums for *;

    /**
     * @dev Milestone data structure with integrated royalty
     * @param id Unique identifier
     * @param name Human-readable name
     * @param totalAmount Total payment amount (seller + royalty)
     * @param sellerAmount Amount seller will receive
     * @param royaltyAmount Royalty amount
     * @param status Current state
     * @param fundsReleased If funds were distributed
     */
    struct MilestoneData {
        string id;
        string name;
        uint256 totalAmount;
        uint256 sellerAmount;
        uint256 royaltyAmount;
        EscrowEnums.MilestoneStatus status;
        bool fundsReleased;
    }

    MilestoneData[] public milestones;
    mapping(string => uint256) public milestoneIndex; // id => index+1

    event MilestoneCreated(
        string indexed id, 
        string name, 
        uint256 totalAmount,
        uint256 sellerAmount,
        uint256 royaltyAmount
    );
    event StatusChanged(string indexed id, EscrowEnums.MilestoneStatus newStatus);
    event FundsReleased(string indexed id, uint256 sellerAmount, uint256 royaltyAmount);
    event AmountAdjusted(string indexed id, uint256 newTotalAmount);

    /**
     * @dev Initializes the contract setting the initial owner
     * @param initialOwner The address of the initial owner
     */
    constructor(address initialOwner) Ownable(initialOwner) {
        // No additional initialization needed
    }

    /**
     * @dev Create a new milestone with explicit amounts
     * @param id Unique identifier
     * @param name Human-readable name
     * @param totalAmount Total payment amount
     * @param sellerAmount Amount going to seller
     * @param royaltyAmount Amount going to royalty receiver
     */
    function createMilestone(
        string memory id,
        string memory name,
        uint256 totalAmount,
        uint256 sellerAmount,
        uint256 royaltyAmount
    ) external onlyOwner {
        require(bytes(id).length > 0, "Empty ID");
        require(bytes(name).length > 0, "Empty name");
        require(milestoneIndex[id] == 0, "Duplicate ID");
        require(sellerAmount + royaltyAmount == totalAmount, "Amounts mismatch");

        milestones.push(MilestoneData({
            id: id,
            name: name,
            totalAmount: totalAmount,
            sellerAmount: sellerAmount,
            royaltyAmount: royaltyAmount,
            status: EscrowEnums.MilestoneStatus.INIT,
            fundsReleased: false
        }));
        milestoneIndex[id] = milestones.length;
        emit MilestoneCreated(id, name, totalAmount, sellerAmount, royaltyAmount);
    }

    /**
     * @dev Update milestone status (forward only)
     * @param id Milestone ID
     * @param newStatus Status to transition to
     */
    function updateStatus(string memory id, EscrowEnums.MilestoneStatus newStatus) external onlyOwner {
        uint256 idx = milestoneIndex[id] - 1;
        require(uint256(newStatus) > uint256(milestones[idx].status), "Status cannot be reversed");
        milestones[idx].status = newStatus;
        emit StatusChanged(id, newStatus);
    }

    /**
     * @dev Mark funds as released
     * @param id Milestone ID
     */
    function markFundsReleased(string memory id) external onlyOwner {
        uint256 idx = milestoneIndex[id] - 1;
        MilestoneData storage m = milestones[idx];
        require(m.status == EscrowEnums.MilestoneStatus.RELEASED, "Not released");
        require(!m.fundsReleased, "Already released");
        m.fundsReleased = true;
        emit FundsReleased(id, m.sellerAmount, m.royaltyAmount);
    }

    /**
     * @dev Update milestone amounts (only before release)
     * @param id Milestone ID
     * @param newTotalAmount New total amount
     */
    function updateAmount(string memory id, uint256 newTotalAmount) external onlyOwner {
        uint256 idx = milestoneIndex[id] - 1;
        MilestoneData storage m = milestones[idx];
        require(m.status == EscrowEnums.MilestoneStatus.FUNDED, "Can only adjust funded milestones");
        require(newTotalAmount < m.totalAmount, "Can only decrease amount");
        
        // Calculate new amounts while maintaining the same royalty ratio
        uint256 royaltyPercentage = (m.royaltyAmount * 10000) / m.totalAmount; // Basis points
        m.totalAmount = newTotalAmount;
        m.royaltyAmount = (newTotalAmount * royaltyPercentage) / 10000;
        m.sellerAmount = newTotalAmount - m.royaltyAmount;
        
        emit AmountAdjusted(id, newTotalAmount);
    }

    /**
     * @dev Get total number of milestones
     * @return uint256 Count of milestones
     */
    function getTotalMilestones() external view returns (uint256) {
        return milestones.length;
    }

    /**
     * @dev Get milestone data by ID
     * @param id Milestone ID to lookup
     * @return MilestoneData Full milestone data
     */
    function getMilestone(string memory id) external view returns (MilestoneData memory) {
        require(milestoneIndex[id] != 0, "Milestone not found");
        return milestones[milestoneIndex[id] - 1];
    }

    /**
     * @dev Get all milestones
     * @return MilestoneData[] Array of all milestones
     */
    function getAllMilestones() external view returns (MilestoneData[] memory) {
        return milestones;
    }

    /**
     * @dev Get multiple milestones by IDs
     * @param ids Array of milestone IDs
     * @return MilestoneData[] Array of requested milestones
     */
    function getMilestonesByIds(string[] memory ids) external view returns (MilestoneData[] memory) {
        MilestoneData[] memory result = new MilestoneData[](ids.length);
        for (uint256 i = 0; i < ids.length; i++) {
            require(milestoneIndex[ids[i]] != 0, "Milestone not found");
            result[i] = milestones[milestoneIndex[ids[i]] - 1];
        }
        return result;
    }

    /**
     * @dev Check if all milestones are completed
     * @return bool True if all milestones are released
     */
    function allMilestonesCompleted() external view returns (bool) {
        for (uint256 i = 0; i < milestones.length; i++) {
            if (milestones[i].status != EscrowEnums.MilestoneStatus.RELEASED) {
                return false;
            }
        }
        return true;
    }
}