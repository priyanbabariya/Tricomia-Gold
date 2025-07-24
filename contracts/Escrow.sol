// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./EscrowEnums.sol";
import "./Milestone.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title Advanced Escrow Contract
 * @dev Handles both installment and full payments with integrated royalty amounts
 */
contract Escrow is 
    Initializable,
    UUPSUpgradeable,
    AccessControlUpgradeable,
    ReentrancyGuardUpgradeable,
    PausableUpgradeable 
{
    using EscrowEnums for *;

    // Roles
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant BUYER_ROLE = keccak256("BUYER_ROLE");
    bytes32 public constant SELLER_ROLE = keccak256("SELLER_ROLE");
    bytes32 public constant ROYALTY_ROLE = keccak256("ROYALTY_ROLE");

    // Contract State
    IERC20 public paymentToken;
    Milestone public milestoneContract;
    address public royaltyReceiver;
    address public buyer;
    address public seller;
    uint256 public orderValue;
    EscrowEnums.OrderStatus public orderStatus;
    EscrowEnums.OrderType public orderType;
    
    // Operational Controls
    bool public withdrawPaused;
    uint256 public disputeEndTime;
    
    // Tracking
    mapping(string => bool) public buyerApprovals;
    mapping(string => bool) public sellerApprovals;
    mapping(string => bool) public milestoneCompleted;
    uint256 public fullPaymentAmount;
    bool public fullPaymentDeposited;

    // Events
    event FundsDeposited(string indexed id, uint256 amount);
    event PaymentReleased(string indexed id, uint256 sellerAmount, uint256 royaltyAmount);
    event OrderCancelled(address indexed initiator, uint256 refundAmount);
    event DisputeRaised(address indexed party, uint256 duration);
    event DisputeResolved(address indexed resolver, bool buyerFavored);
    event WithdrawPaused(bool paused);
    event FullPaymentMade(address indexed buyer, uint256 amount);
    event MilestoneAdjusted(string indexed id, uint256 newAmount, uint256 refundAmount);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @dev Initialize the escrow contract
     * @param _paymentToken ERC20 token address
     * @param _admin Admin address
     * @param _buyer Buyer address
     * @param _seller Seller address
     * @param _royaltyReceiver Royalty recipient
     * @param _orderValue Total order value
     * @param _orderType Order type (INSTALLMENT or FULL_PAYMENT)
     * @param _milestoneContract Milestone contract address
     */
    function initialize(
        address _paymentToken,
        address _admin,
        address _buyer,
        address _seller,
        address _royaltyReceiver,
        uint256 _orderValue,
        EscrowEnums.OrderType _orderType,
        address _milestoneContract
    ) external initializer {
        __AccessControl_init();
        __ReentrancyGuard_init();
        __UUPSUpgradeable_init();
        __Pausable_init();

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(ADMIN_ROLE, _admin);
        _grantRole(BUYER_ROLE, _buyer);
        _grantRole(SELLER_ROLE, _seller);
        _grantRole(ROYALTY_ROLE, _royaltyReceiver);

        paymentToken = IERC20(_paymentToken);
        royaltyReceiver = _royaltyReceiver;
        buyer = _buyer;
        seller = _seller;
        orderValue = _orderValue;
        orderType = _orderType;
        orderStatus = EscrowEnums.OrderStatus.OPEN;
        milestoneContract = Milestone(_milestoneContract);
    }

    /**
     * @dev Deposit funds for a specific milestone (INSTALLMENT mode only)
     * @param id Milestone ID to fund
     */
    function payForMilestone(string memory id) external onlyRole(BUYER_ROLE) nonReentrant whenNotPaused {
        require(orderType == EscrowEnums.OrderType.INSTALLMENT, "Only for installment orders");
        Milestone.MilestoneData memory m = milestoneContract.getMilestone(id);
        
        require(m.status == EscrowEnums.MilestoneStatus.INIT, "Invalid status");
        require(
            paymentToken.balanceOf(msg.sender) >= m.totalAmount &&
            paymentToken.allowance(msg.sender, address(this)) >= m.totalAmount,
            "Insufficient funds/allowance"
        );

        require(paymentToken.transferFrom(msg.sender, address(this), m.totalAmount), "Transfer failed");
        milestoneContract.updateStatus(id, EscrowEnums.MilestoneStatus.FUNDED);
        buyerApprovals[id] = true;
        emit FundsDeposited(id, m.totalAmount);
    }

    /**
     * @dev Make full payment for the entire order (FULL_PAYMENT mode only)
     */
    function makeFullPayment() external onlyRole(BUYER_ROLE) nonReentrant whenNotPaused {
        require(orderType == EscrowEnums.OrderType.FULL_PAYMENT, "Only for full payment orders");
        require(!fullPaymentDeposited, "Payment already made");
        
        Milestone.MilestoneData[] memory allMilestones = milestoneContract.getAllMilestones();
        uint256 totalRequired;
        
        for (uint256 i = 0; i < allMilestones.length; i++) {
            totalRequired += allMilestones[i].totalAmount;
        }

        require(
            paymentToken.balanceOf(msg.sender) >= totalRequired &&
            paymentToken.allowance(msg.sender, address(this)) >= totalRequired,
            "Insufficient funds/allowance"
        );

        require(paymentToken.transferFrom(msg.sender, address(this), totalRequired), "Transfer failed");
        
        fullPaymentAmount = totalRequired;
        fullPaymentDeposited = true;
        orderStatus = EscrowEnums.OrderStatus.CLOSED_FOR_BUYER;
        
        emit FullPaymentMade(msg.sender, totalRequired);
    }

    /**
     * @dev Release payment for a milestone
     * @param id Milestone ID to release
     */
    function releasePayment(string memory id) external onlyRole(ADMIN_ROLE) nonReentrant whenNotPaused {
        require(!withdrawPaused, "Withdrawals paused");
        Milestone.MilestoneData memory m = milestoneContract.getMilestone(id);
        
        require(m.status == EscrowEnums.MilestoneStatus.FUNDED, "Not funded");
        require(buyerApprovals[id] || fullPaymentDeposited, "Payment not approved");

        require(paymentToken.transfer(seller, m.sellerAmount), "Seller transfer failed");
        require(paymentToken.transfer(royaltyReceiver, m.royaltyAmount), "Royalty transfer failed");
        
        milestoneContract.updateStatus(id, EscrowEnums.MilestoneStatus.RELEASED);
        milestoneContract.markFundsReleased(id);
        sellerApprovals[id] = true;
        milestoneCompleted[id] = true;
        
        if (_allMilestonesCompleted()) {
            orderStatus = EscrowEnums.OrderStatus.CLOSED;
            if (orderType == EscrowEnums.OrderType.FULL_PAYMENT) {
                uint256 remainingBalance = paymentToken.balanceOf(address(this));
                if (remainingBalance > 0) {
                    require(paymentToken.transfer(buyer, remainingBalance), "Refund failed");
                }
            }
        }
        
        emit PaymentReleased(id, m.sellerAmount, m.royaltyAmount);
    }

    /**
     * @dev Cancel order and refund buyer
     */
    function cancelOrder() external onlyRole(ADMIN_ROLE) nonReentrant {
        require(orderStatus != EscrowEnums.OrderStatus.CLOSED, "Order closed");
        uint256 balance = paymentToken.balanceOf(address(this));
        require(balance > 0, "No funds to refund");
        
        if (orderType == EscrowEnums.OrderType.FULL_PAYMENT) {
            require(paymentToken.transfer(buyer, balance), "Refund failed");
        } else {
            uint256 refundAmount = _calculateRefundableAmount();
            require(paymentToken.transfer(buyer, refundAmount), "Refund failed");
        }
        
        orderStatus = EscrowEnums.OrderStatus.REFUND_BUYER;
        emit OrderCancelled(msg.sender, balance);
    }

    /**
     * @dev Raise a dispute
     * @param duration Dispute duration in seconds
     */
    function raiseDispute(uint256 duration) external {
        require(
            hasRole(BUYER_ROLE, msg.sender) || 
            hasRole(SELLER_ROLE, msg.sender),
            "Not a party"
        );
        disputeEndTime = block.timestamp + duration;
        emit DisputeRaised(msg.sender, duration);
    }

    /**
     * @dev Resolve a dispute
     * @param buyerFavored Whether buyer should be favored
     * @param refundAmount Amount to refund to favored party
     */
    function resolveDispute(bool buyerFavored, uint256 refundAmount) external onlyRole(ADMIN_ROLE) nonReentrant {
        require(block.timestamp < disputeEndTime, "Dispute period ended");
        require(paymentToken.balanceOf(address(this)) >= refundAmount, "Insufficient funds");
        
        address recipient = buyerFavored ? buyer : seller;
        require(paymentToken.transfer(recipient, refundAmount), "Refund failed");
        emit DisputeResolved(msg.sender, buyerFavored);
    }

    /**
     * @dev Admin can adjust the last milestone amount (only decrease)
     * @param id Milestone ID to adjust
     * @param newAmount New amount (must be less than current amount)
     */
    function adjustLastMilestone(string memory id, uint256 newAmount) 
        external 
        onlyRole(ADMIN_ROLE) 
        nonReentrant 
        whenNotPaused 
    {
        require(!_allMilestonesCompleted(), "All milestones completed");
        
        Milestone.MilestoneData memory m = milestoneContract.getMilestone(id);
        require(newAmount < m.totalAmount, "Can only decrease amount");
        require(m.status == EscrowEnums.MilestoneStatus.FUNDED, "Milestone not funded");

        // Calculate refund amount
        uint256 refundAmount = m.totalAmount - newAmount;
        
        // Update milestone amount
        milestoneContract.updateAmount(id, newAmount);
        
        // Refund difference to buyer
        require(paymentToken.transfer(buyer, refundAmount), "Refund failed");

        emit MilestoneAdjusted(id, newAmount, refundAmount);
    }

    /**
     * @dev Pause or unpause withdrawals
     * @param paused Whether to pause withdrawals
     */
    function setWithdrawPaused(bool paused) external onlyRole(ADMIN_ROLE) {
        withdrawPaused = paused;
        emit WithdrawPaused(paused);
    }

    // ==============
    // View Functions
    // ==============

    /**
     * @dev Check if all milestones are completed
     * @return bool True if all milestones are completed
     */
    function isOrderComplete() external view returns (bool) {
        return _allMilestonesCompleted();
    }

    /**
     * @dev Get contract balance
     * @return uint256 Current token balance
     */
    function getBalance() external view returns (uint256) {
        return paymentToken.balanceOf(address(this));
    }

    // ========================
    // Internal Utility Functions
    // ========================

    /**
     * @dev Check if all milestones are completed
     * @return bool True if all milestones are completed
     */
    function _allMilestonesCompleted() internal view returns (bool) {
        Milestone.MilestoneData[] memory allMilestones = milestoneContract.getAllMilestones();
        for (uint256 i = 0; i < allMilestones.length; i++) {
            if (!milestoneCompleted[allMilestones[i].id]) {
                return false;
            }
        }
        return true;
    }

    /**
     * @dev Calculate refundable amount for installment orders
     * @return uint256 Total refundable amount
     */
    function _calculateRefundableAmount() internal view returns (uint256) {
        uint256 refundAmount;
        Milestone.MilestoneData[] memory allMilestones = milestoneContract.getAllMilestones();
        
        for (uint256 i = 0; i < allMilestones.length; i++) {
            if (buyerApprovals[allMilestones[i].id] && !milestoneCompleted[allMilestones[i].id]) {
                refundAmount += allMilestones[i].totalAmount;
            }
        }
        
        return refundAmount;
    }

    /**
     * @dev Authorize contract upgrade
     * @param newImplementation Address of new implementation
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyRole(DEFAULT_ADMIN_ROLE) {}
}