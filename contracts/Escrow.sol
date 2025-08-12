// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./MilestoneInternal.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "hardhat/console.sol";
/**
 * @title Advanced Escrow Contract
 * @notice Manages secure payments with milestones, royalty distribution, and dispute resolution
 */
contract Escrow is
    MilestoneInternal,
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

    // State Variables
    IERC20 public paymentToken;
    address public royaltyReceiver;
    address public buyer;
    address public seller;
    EscrowEnums.OrderStatus public orderStatus;
    EscrowEnums.OrderType public orderType;
    EscrowEnums.OrderMode public orderMode;
    bool public withdrawPaused;
    uint256 public disputeEndTime;
    uint256 public fullPaymentAmount;
    uint256 public recurringAmount;
    string public contratcId;
    bool public fullPaymentDeposited;
    bool public milestonesInitialized;
    bool public isFirst;

    // Mappings
    mapping(string => bool) public buyerApprovals;
    mapping(string => bool) public sellerApprovals;
    mapping(string => bool) public milestoneCompleted;

    // Events
    event FundsDeposited(string indexed id, uint256 amount);
    event PaymentReleased(
        string indexed id,
        uint256 sellerAmount,
        uint256 royaltyAmount
    );
    event OrderCancelled(address indexed initiator, uint256 refundAmount);
    event DisputeRaised(address indexed party, uint256 duration);
    event DisputeResolved(address indexed resolver, bool buyerFavored);
    event WithdrawPaused(bool paused);
    event FullPaymentMade(address indexed buyer, uint256 amount);
    event MilestoneAdjusted(
        string indexed id,
        uint256 newAmount,
        uint256 refundAmount
    );
    event MilestonesInitialized(MilestoneData[] milestones);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @dev Initialize the escrow contract with basic configuration
     * @param _paymentToken ERC20 token address for payments
     * @param _admin Admin/owner address
     * @param _buyer Buyer address
     * @param _seller Seller address
     * @param _royaltyReceiver Royalty recipient address
     * @param _orderType 0 for INSTALLMENT, 1 for FULL_PAYMENT
     * @param totalNumberOfMilestones Max milestones allowed
     */
    function initialize(
        address _paymentToken,
        address _admin,
        address _defaultAdmin,
        address _buyer,
        address _seller,
        address _royaltyReceiver,
        uint8 _orderType,
        uint256 totalNumberOfMilestones,
        uint256 _recurringAmount,
        EscrowEnums.OrderMode _orderMode,
        string memory _contractId
    ) external initializer {
        // Initialize parent contracts
        __AccessControl_init();
        __ReentrancyGuard_init();
        __UUPSUpgradeable_init();
        __Pausable_init();

        // Validate and set addresses
        require(_paymentToken != address(0), "Invalid payment token");
        paymentToken = IERC20(_paymentToken);

        require(_defaultAdmin != address(0), "Invalid default admin");
        _grantRole(DEFAULT_ADMIN_ROLE, _defaultAdmin);
        require(_admin != address(0), "Invalid admin");
        _grantRole(ADMIN_ROLE, _admin);

        require(_buyer != address(0), "Invalid buyer");
        buyer = _buyer;
        _grantRole(BUYER_ROLE, buyer);

        require(_seller != address(0), "Invalid seller");
        seller = _seller;
        _grantRole(SELLER_ROLE, seller);

        require(_royaltyReceiver != address(0), "Invalid royalty receiver");
        royaltyReceiver = _royaltyReceiver;
        _grantRole(ROYALTY_ROLE, royaltyReceiver);

        // Set order details
        orderType = EscrowEnums.OrderType(_orderType);
        orderMode = _orderMode;
        contratcId = _contractId;
        orderStatus = EscrowEnums.OrderStatus.OPEN;
        _maxMilestones = totalNumberOfMilestones;
        recurringAmount = _recurringAmount;
        milestonesInitialized = false;
        isFirst = false;
    }

    /**
     * @dev Initialize milestones after contract deployment
     * @param milestonesData Array of initial milestone data
     */
    function createMilestones(
        MilestoneData[] calldata milestonesData
    ) external onlyRole(ADMIN_ROLE) {
        require(!milestonesInitialized, "Milestones already initialized");
        require(milestonesData.length > 0, "No milestones provided");
        require(milestonesData.length <= _maxMilestones, "Too many milestones");

        _createInitialMilestones(milestonesData);
        milestonesInitialized = true;

        emit MilestonesInitialized(milestonesData);
    }

    // ============== CORE FUNCTIONALITY ==============

    /**
     * @dev Deposit funds for a specific milestone (INSTALLMENT mode)
     */
    function payForMilestone(
        string calldata id
    ) external onlyRole(BUYER_ROLE) nonReentrant whenNotPaused {
        require(milestonesInitialized, "Milestones not initialized");
        require(
            orderType == EscrowEnums.OrderType.INSTALLMENT,
            "Only for installment orders"
        );

        MilestoneData memory m = _getMilestone(id);
        require(m.status == EscrowEnums.MilestoneStatus.INIT, "Invalid status");

        uint256 amount;

        if (!isFirst) {
            if (orderMode == EscrowEnums.OrderMode.RECURRING) {
                amount = m.totalAmount + recurringAmount;
            } else {
                amount = m.totalAmount;
            }

            require(
                paymentToken.transferFrom(msg.sender, address(this), amount),
                "Transfer failed"
            );

            console.log("seller amount", m.sellerAmount);

            require(
                paymentToken.transfer(seller, m.sellerAmount),
                "Seller transfer failed"
            );

            require(
                paymentToken.transfer(royaltyReceiver, m.royaltyAmount),
                "Royalty transfer failed"
            );

            _updateStatus(id, EscrowEnums.MilestoneStatus.RELEASED);

            _markFundsReleased(id);
            sellerApprovals[id] = true;
            milestoneCompleted[id] = true;
        } else {
            uint256 amount = m.totalAmount;
            require(
                paymentToken.transferFrom(msg.sender, address(this), amount),
                "Transfer failed"
            );

            _updateStatus(id, EscrowEnums.MilestoneStatus.FUNDED);
        }

        isFirst = true;
        buyerApprovals[id] = true;
        emit FundsDeposited(id, amount);
    }

    /**
     * @dev Make full payment for entire order (FULL_PAYMENT mode)
     */
    function makeFullPayment(
        string memory firstMilestoneId
    ) external onlyRole(BUYER_ROLE) nonReentrant whenNotPaused {
        require(milestonesInitialized, "Milestones not initialized");
        require(
            orderType == EscrowEnums.OrderType.FULL_PAYMENT,
            "Only for full payment"
        );
        require(!fullPaymentDeposited, "Payment already made");

        uint256 totalRequired = _calculateTotalRequired();

        if (orderMode == EscrowEnums.OrderMode.RECURRING) {
            totalRequired = totalRequired + recurringAmount;
        }

        require(totalRequired > 0, "No payment required");
        require(
            paymentToken.transferFrom(msg.sender, address(this), totalRequired),
            "Transfer failed"
        );

        MilestoneData memory m = _getMilestone(firstMilestoneId);

        require(
            paymentToken.transfer(seller, m.sellerAmount),
            "Seller transfer failed"
        );

        require(
            paymentToken.transfer(royaltyReceiver, m.royaltyAmount),
            "Royalty transfer failed"
        );

        _updateStatus(firstMilestoneId, EscrowEnums.MilestoneStatus.RELEASED);
        _markFundsReleased(firstMilestoneId);
        sellerApprovals[firstMilestoneId] = true;
        milestoneCompleted[firstMilestoneId] = true;

        fullPaymentAmount = totalRequired;
        fullPaymentDeposited = true;
        orderStatus = EscrowEnums.OrderStatus.CLOSED_FOR_BUYER;
        emit FullPaymentMade(msg.sender, totalRequired);
    }

    /**
     * @dev Release payment for completed milestone
     */
    function releasePayment(
        string calldata id
    ) external onlyRole(ADMIN_ROLE) nonReentrant whenNotPaused {
        require(milestonesInitialized, "Milestones not initialized");
        require(!withdrawPaused, "Withdrawals paused");

        MilestoneData memory m = _getMilestone(id);

        if (orderType == EscrowEnums.OrderType.INSTALLMENT) {
            require(
                m.status == EscrowEnums.MilestoneStatus.FUNDED,
                "Not funded"
            );
        } else {
            require(
                orderStatus == EscrowEnums.OrderStatus.CLOSED_FOR_BUYER,
                "Not funded"
            );
        }

        require(
            buyerApprovals[id] || fullPaymentDeposited,
            "Payment not approved"
        );

        // Distribute funds
        require(
            paymentToken.transfer(seller, m.sellerAmount),
            "Seller transfer failed"
        );
        require(
            paymentToken.transfer(royaltyReceiver, m.royaltyAmount),
            "Royalty transfer failed"
        );

        // Update state
        _updateStatus(id, EscrowEnums.MilestoneStatus.RELEASED);
        _markFundsReleased(id);
        sellerApprovals[id] = true;
        milestoneCompleted[id] = true;

        // Finalize order if complete
        if (_allMilestonesCompleted()) {
            orderStatus = EscrowEnums.OrderStatus.CLOSED;
            if (orderType == EscrowEnums.OrderType.FULL_PAYMENT) {
                _refundRemainingBalance();
            }
        }

        emit PaymentReleased(id, m.sellerAmount, m.royaltyAmount);
    }

    // ============== DISPUTE RESOLUTION ==============

    /**
     * @dev Raise a dispute by either party
     */
    function raiseDispute(uint256 duration) external {
        require(milestonesInitialized, "Milestones not initialized");
        require(
            hasRole(BUYER_ROLE, msg.sender) || hasRole(SELLER_ROLE, msg.sender),
            "Not a party"
        );
        require(duration > 0, "Invalid duration");
        disputeEndTime = block.timestamp + duration;
        emit DisputeRaised(msg.sender, duration);
    }

    /**
     * @dev Resolve dispute and distribute funds
     */
    function resolveDispute(
        bool buyerFavored,
        uint256 refundAmount
    ) external onlyRole(ADMIN_ROLE) nonReentrant {
        require(block.timestamp < disputeEndTime, "Dispute period ended");
        require(
            refundAmount > 0 &&
                refundAmount <= paymentToken.balanceOf(address(this)),
            "Invalid amount"
        );

        address recipient = buyerFavored ? buyer : seller;
        require(
            paymentToken.transfer(recipient, refundAmount),
            "Transfer failed"
        );
        emit DisputeResolved(msg.sender, buyerFavored);
    }

    // ============== ADMIN FUNCTIONS ==============

    /**
     * @dev Cancel order and refund buyer
     */
    function cancelOrder(
        address beneficiaryAddress,
        uint256 recurringDeposit
    ) external onlyRole(ADMIN_ROLE) nonReentrant {
        require(orderStatus != EscrowEnums.OrderStatus.CLOSED, "Order closed");

        uint256 balance = paymentToken.balanceOf(address(this));
        require(balance > 0, "No funds to refund");

        uint256 refundAmount = orderType == EscrowEnums.OrderType.FULL_PAYMENT
            ? _calculateRefundableAmountForFullpayment()
            : _calculateRefundableAmountForInstallment();

        if (orderMode == EscrowEnums.OrderMode.RECURRING) {
            require(
                balance >= refundAmount + recurringDeposit,
                "not enough money for pay"
            );
            require(
                paymentToken.transfer(beneficiaryAddress, recurringDeposit),
                "Refund failed"
            );
            require(
                paymentToken.transfer(buyer, refundAmount),
                "Refund failed"
            );
        } else {
            require(balance >= refundAmount, "not enough money for pay");
            require(
                paymentToken.transfer(buyer, refundAmount),
                "Refund failed"
            );
        }

        orderStatus = EscrowEnums.OrderStatus.REFUND_BUYER;
        emit OrderCancelled(msg.sender, refundAmount);
    }

    /**
     * @dev Adjust milestone amount (decrease only)
     */
    function adjustLastMilestone(
        string calldata id,
        uint256 newAmount
    ) external onlyRole(ADMIN_ROLE) nonReentrant whenNotPaused {
        require(!_allMilestonesCompleted(), "All milestones completed");

        MilestoneData memory m = _getMilestone(id);
        require(newAmount > 0 && newAmount < m.totalAmount, "Invalid amount");
        _updateAmount(id, newAmount);
        uint256 refundAmount;
        if (m.status == EscrowEnums.MilestoneStatus.FUNDED) {
            refundAmount = m.totalAmount - newAmount;
            require(
                paymentToken.transfer(buyer, refundAmount),
                "Refund failed"
            );
        }

        emit MilestoneAdjusted(id, newAmount, refundAmount);
    }

    /**
     * @dev Toggle withdrawal pause status
     */
    function setWithdrawPaused(bool paused) external onlyRole(ADMIN_ROLE) {
        withdrawPaused = paused;
        emit WithdrawPaused(paused);
    }

    // ============== VIEW FUNCTIONS ==============

    function getMilestone(
        string calldata id
    ) external view returns (MilestoneData memory) {
        return _getMilestone(id);
    }

    function getAllMilestones() external view returns (MilestoneData[] memory) {
        return _getAllMilestones();
    }

    function isOrderComplete() external view returns (bool) {
        return _allMilestonesCompleted();
    }

    function getBalance() external view returns (uint256) {
        return paymentToken.balanceOf(address(this));
    }

    function getMaxMilestones() external view returns (uint256) {
        return _maxMilestones;
    }

    function areMilestonesInitialized() external view returns (bool) {
        return milestonesInitialized;
    }

    // ============== INTERNAL FUNCTIONS ==============

    function _createInitialMilestones(
        MilestoneData[] memory milestonesData
    ) internal {
        for (uint256 i = 0; i < milestonesData.length; i++) {
            MilestoneData memory m = milestonesData[i];
            require(m.totalAmount > 0 && m.sellerAmount > 0, "Invalid amounts");
            _createMilestone(
                m.id,
                m.name,
                m.orderAmount,
                m.totalAmount,
                m.sellerAmount,
                m.royaltyAmount,
                m.discountAmount
            );
        }
    }

    function _calculateTotalRequired() internal view returns (uint256 total) {
        MilestoneData[] memory milestones = _getAllMilestones();
        for (uint256 i = 0; i < milestones.length; i++) {
            total += milestones[i].totalAmount;
        }
    }

    function _refundRemainingBalance() internal {
        uint256 balance = paymentToken.balanceOf(address(this));
        if (balance > 0) {
            require(paymentToken.transfer(buyer, balance), "Refund failed");
        }
    }

    function _calculateRefundableAmountForInstallment()
        internal
        view
        returns (uint256 refund)
    {
        MilestoneData[] memory milestones = _getAllMilestones();
        for (uint256 i = 0; i < milestones.length; i++) {
            if (
                buyerApprovals[milestones[i].id] &&
                !milestoneCompleted[milestones[i].id]
            ) {
                refund += milestones[i].totalAmount;
            }
        }
    }

    function _calculateRefundableAmountForFullpayment()
        internal
        view
        returns (uint256 refund)
    {
        require(
            orderStatus == EscrowEnums.OrderStatus.CLOSED_FOR_BUYER,
            "Invalid function call due to status mismatch"
        );

        MilestoneData[] memory milestones = _getAllMilestones();
        for (uint256 i = 0; i < milestones.length; i++) {
            if (!milestoneCompleted[milestones[i].id]) {
                refund += milestones[i].totalAmount;
            }
        }
    }

    function _authorizeUpgrade(
        address
    ) internal override onlyRole(DEFAULT_ADMIN_ROLE) {}
}
