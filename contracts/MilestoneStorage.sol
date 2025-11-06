// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./EscrowEnums.sol";

contract MilestoneStorage {
    using EscrowEnums for *;

    struct MilestoneData {
        string id;
        string name;
        uint256 orderAmount;
        uint256 totalAmount;
        uint256 sellerAmount;
        uint256 royaltyAmount;
        uint256 discountAmount;
        uint256 recurringAmount; 
        EscrowEnums.MilestoneStatus status;
        bool fundsReleased;
    }

    MilestoneData[] internal _milestones;
    mapping(string => uint256) internal _milestoneIndex;
    uint256 internal _maxMilestones; // Added max milestones limit
}