// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./MilestoneContract.sol";
import "./Enum.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/security/PausableUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract Escrow is
    Initializable,
    UUPSUpgradeable,
    AccessControlUpgradeable,
    ReentrancyGuardUpgradeable,
    PausableUpgradeable
{
    // Roles
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant BUYER_ROLE = keccak256("BUYER_ROLE");
    bytes32 public constant SELLER_ROLE = keccak256("SELLER_ROLE");
    bytes32 public constant ROYALTY_RECEIVER_ROLE =
        keccak256("ROYALTY_RECEIVER_ROLE");

    // Constants
    uint256 public constant PERCENTAGE_BASE = 1000; // Basis points (1000 = 100%)
    uint256 public constant MAX_ROYALTY = 100; // 10% maximum royalty (100 basis points)

    // State variables
    address public TOKEN_ADDRESS;
    address public buyerAddress;
    address public sellerAddress;
    address public royaltyReceiverAddress;
    uint256 public ROYALTY_PERCENTAGE;
    uint256 public SELLER_PERCENTAGE;
    bool public isTokenAssociated;
    bool public isInitiatedEscrow;
    bool public withdrawPaused;
    uint8 public totalMilestones;

    // Order details
    uint256 public ORDER_VALUE;
    OrderType public ORDER_TYPE;
    OrderStatus public ORDER_STATUS;

    // Milestones
    uint256 public buyerDiscountValue;
    MileStone public buyerInstallmentMileStone;
    MileStone public sellerPaymentReleaseMileStone;

    struct MileStoneDetails {
        MileStone milestone;
        uint256 amount;
        uint8 amountPr;
        bool isInitiated;
        bool isCheckedForBuyer;
        bool isCheckedForSeller;
    }

    MileStoneDetails[] public mileStoneDetails;

    // Events
    event EscrowInitialized(
        address indexed initializer,
        address adminAddress,
        address buyerAddress,
        address sellerAddress,
        address royaltyReceiver,
        uint256 royaltyPercentage,
        uint256 orderValue,
        OrderType orderType,
        uint8 totalMilestones
    );
    event TokenAssociated(address indexed token, bool isAssociated);
    event PaymentInitialized(
        address indexed initializer,
        OrderType orderType,
        bool isInitialized
    );
    event FullPaymentCompleted(
        address indexed buyer,
        uint256 payAmount,
        uint256 royaltyAmount,
        uint256 orderValue,
        MileStone milestone
    );
    event MilestoneInitialized(
        address indexed admin,
        uint8 milestoneId,
        bool isInitialized
    );
    event ScheduledPaymentCompleted(
        address indexed buyer,
        uint8 milestoneId,
        uint256 payAmount,
        uint256 royaltyAmount,
        uint256 milestoneAmount,
        MileStone milestone
    );
    event PaymentReleased(
        address indexed admin,
        uint8 milestoneId,
        uint256 payAmount,
        uint256 royaltyAmount,
        uint256 milestoneAmount,
        MileStone milestone
    );
    event MilestoneNegotiated(
        address indexed admin,
        uint256 newAmount,
        uint256 discountValue,
        uint256 timestamp
    );
    event DisputeRaised(
        address indexed disputeRaiser,
        uint256 time,
        MileStone buyerPaymentStatus,
        MileStone sellerPaymentStatus
    );
    event OrderCancelled(
        address indexed admin,
        uint256 refundAmount,
        address refundReceiver,
        uint256 time
    );
    event RoyaltyWithdrawn(
        address indexed royaltyReceiver,
        uint256 amount,
        uint256 time
    );
    event BuyerDiscountApplied(
        address indexed buyer,
        uint256 amount,
        uint256 time
    );
    event RoyaltyPercentageUpdated(
        address indexed admin,
        uint256 oldPercentage,
        uint256 newPercentage
    );
    event BulkMilestonesCreated(
        address indexed admin,
        uint8[] milestoneIds,
        uint256[] amounts,
        uint8[] percentages
    );
    event WithdrawPaused(address indexed admin, bool isPaused);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address _tokenAddress,
        address _defaultAdminAddress,
        address _adminAddress,
        address _buyerAddress,
        address _sellerAddress,
        address _royaltyReceiver,
        uint256 _orderValue,
        OrderType _orderType,
        uint256 _royaltyPercentage,
        uint8 _totalMilestones
    ) public initializer {
        require(_tokenAddress != address(0), "Zero address: token");
        require(
            _defaultAdminAddress != address(0),
            "Zero address: default admin"
        );
        require(_adminAddress != address(0), "Zero address: admin");
        require(_buyerAddress != address(0), "Zero address: buyer");
        require(_sellerAddress != address(0), "Zero address: seller");
        require(_royaltyReceiver != address(0), "Zero address: royalty");
        require(_orderValue > 0, "Order value must be > 0");
        require(_royaltyPercentage <= MAX_ROYALTY, "Royalty too high");
        require(_totalMilestones > 0, "Must have milestones");

        __AccessControl_init();
        __ReentrancyGuard_init();
        __UUPSUpgradeable_init();
        __Pausable_init();

        _grantRole(DEFAULT_ADMIN_ROLE, _defaultAdminAddress);
        _grantRole(ADMIN_ROLE, _adminAddress);
        _grantRole(BUYER_ROLE, _buyerAddress);
        _grantRole(SELLER_ROLE, _sellerAddress);
        _grantRole(ROYALTY_RECEIVER_ROLE, _royaltyReceiver);

        // Store addresses
        buyerAddress = _buyerAddress;
        sellerAddress = _sellerAddress;
        royaltyReceiverAddress = _royaltyReceiver;
        TOKEN_ADDRESS = _tokenAddress;

        ROYALTY_PERCENTAGE = _royaltyPercentage;
        SELLER_PERCENTAGE = PERCENTAGE_BASE - _royaltyPercentage;
        ORDER_VALUE = _orderValue;
        ORDER_TYPE = _orderType;
        ORDER_STATUS = OrderStatus.OPEN;
        withdrawPaused = false;
        totalMilestones = _totalMilestones;
        isTokenAssociated = false;
        isInitiatedEscrow = false;

        emit EscrowInitialized(
            msg.sender,
            _adminAddress,
            _buyerAddress,
            _sellerAddress,
            _royaltyReceiver,
            _royaltyPercentage,
            _orderValue,
            _orderType,
            _totalMilestones
        );
    }

    function associateToken(address token) external onlyRole(ADMIN_ROLE) {
        require(token != address(0), "Invalid token address");
        require(!isTokenAssociated, "Token already associated");

        TOKEN_ADDRESS = token;
        isTokenAssociated = true;

        emit TokenAssociated(token, true);
    }

    function initPaymentForEscrow() external onlyRole(ADMIN_ROLE) {
        require(ORDER_TYPE == OrderType.ESCROW, "Order type mismatch");
        require(ORDER_STATUS == OrderStatus.OPEN, "Order status mismatch");
        require(!isInitiatedEscrow, "Payment already initialized");

        isInitiatedEscrow = true;
        emit PaymentInitialized(msg.sender, ORDER_TYPE, true);
    }

    function bulkCreateMilestones(
        uint8[] calldata milestoneIds,
        uint256[] calldata amounts,
        uint8[] calldata percentages
    ) external onlyRole(ADMIN_ROLE) {
        require(
            milestoneIds.length == totalMilestones,
            "Milestone count mismatch"
        );
        require(amounts.length == totalMilestones, "Amounts count mismatch");
        require(
            percentages.length == totalMilestones,
            "Percentages count mismatch"
        );

        uint8 totalPercent;
        for (uint256 i = 0; i < totalMilestones; i++) {
            require(percentages[i] > 0, "Percentage must be > 0");
            totalPercent += percentages[i];

            mileStoneDetails.push(
                MileStoneDetails({
                    milestone: MileStone(i),
                    amount: amounts[i],
                    amountPr: percentages[i],
                    isInitiated: false,
                    isCheckedForBuyer: false,
                    isCheckedForSeller: false
                })
            );
        }

        require(totalPercent == 100, "Percentages must sum to 100");

        emit BulkMilestonesCreated(
            msg.sender,
            milestoneIds,
            amounts,
            percentages
        );
    }

    function updateRoyaltyPercentage(uint256 newRoyaltyPercentage)
        external
        onlyRole(ADMIN_ROLE)
    {
        require(newRoyaltyPercentage <= MAX_ROYALTY, "Royalty exceeds maximum");
        require(newRoyaltyPercentage != ROYALTY_PERCENTAGE, "Same as current");

        uint256 oldRoyalty = ROYALTY_PERCENTAGE;
        ROYALTY_PERCENTAGE = newRoyaltyPercentage;
        SELLER_PERCENTAGE = PERCENTAGE_BASE - newRoyaltyPercentage;

        emit RoyaltyPercentageUpdated(
            msg.sender,
            oldRoyalty,
            newRoyaltyPercentage
        );
    }

    function escrowFullPay()
        external
        onlyRole(BUYER_ROLE)
        nonReentrant
        whenNotPaused
    {
        require(isTokenAssociated, "Token not associated");
        require(ORDER_STATUS == OrderStatus.OPEN, "Order status mismatch");
        require(ORDER_TYPE == OrderType.ESCROW, "Payment method mismatch");
        require(isInitiatedEscrow, "Payment not initialized");

        uint256 royaltyAmount = (ORDER_VALUE * ROYALTY_PERCENTAGE) /
            PERCENTAGE_BASE;
        uint256 payAmount = ORDER_VALUE + royaltyAmount;

        IERC20 token = IERC20(TOKEN_ADDRESS);
        bool success = token.transferFrom(msg.sender, address(this), payAmount);
        require(success, "Token transfer failed");

        ORDER_STATUS = OrderStatus.CLOSED_FOR_BUYER;
        buyerInstallmentMileStone = MileStone.FULL_PAYMENT;

        emit FullPaymentCompleted(
            msg.sender,
            payAmount,
            royaltyAmount,
            ORDER_VALUE,
            MileStone.FULL_PAYMENT
        );
    }

    function initInstallmentForSchedule(uint8 _mileStoneId)
        external
        onlyRole(ADMIN_ROLE)
    {
        require(ORDER_STATUS == OrderStatus.OPEN, "Order status mismatch");
        require(_mileStoneId < totalMilestones, "Invalid Milestone ID");
        require(ORDER_TYPE == OrderType.SCHEDULED, "Order type mismatch");

        if (_mileStoneId != 0) {
            require(
                !mileStoneDetails[_mileStoneId].isInitiated &&
                    mileStoneDetails[_mileStoneId - 1].isInitiated,
                "Invalid sequence"
            );
            require(
                mileStoneDetails[_mileStoneId - 1].isCheckedForBuyer,
                "Previous not fulfilled"
            );
        } else {
            require(
                !mileStoneDetails[_mileStoneId].isInitiated,
                "Already initialized"
            );
        }

        mileStoneDetails[_mileStoneId].isInitiated = true;
        emit MilestoneInitialized(msg.sender, _mileStoneId, true);
    }

    function escrowScheduledPay(uint8 mileStoneId)
        external
        onlyRole(BUYER_ROLE)
        nonReentrant
        whenNotPaused
    {
        require(isTokenAssociated, "Token not associated");
        require(ORDER_TYPE == OrderType.SCHEDULED, "Order type mismatch");
        require(mileStoneId < totalMilestones, "Invalid Milestone ID");
        require(ORDER_STATUS == OrderStatus.OPEN, "Order status mismatch");
        require(
            mileStoneDetails[mileStoneId].isInitiated,
            "Payment not initialized"
        );

        if (mileStoneId != 0) {
            require(
                !mileStoneDetails[mileStoneId].isCheckedForBuyer &&
                    mileStoneDetails[mileStoneId - 1].isCheckedForBuyer,
                "Invalid sequence"
            );
        } else {
            require(
                !mileStoneDetails[mileStoneId].isCheckedForBuyer,
                "Already paid"
            );
        }

        uint256 royaltyAmount = (mileStoneDetails[mileStoneId].amount *
            ROYALTY_PERCENTAGE) / PERCENTAGE_BASE;
        uint256 payAmount = mileStoneDetails[mileStoneId].amount +
            royaltyAmount;

        IERC20 token = IERC20(TOKEN_ADDRESS);
        bool success = token.transferFrom(msg.sender, address(this), payAmount);
        require(success, "Token transfer failed");

        mileStoneDetails[mileStoneId].isCheckedForBuyer = true;

        if (mileStoneId == totalMilestones - 1) {
            ORDER_STATUS = OrderStatus.CLOSED_FOR_BUYER;
        }

        buyerInstallmentMileStone = mileStoneDetails[mileStoneId].milestone;
        emit ScheduledPaymentCompleted(
            msg.sender,
            mileStoneId,
            payAmount,
            royaltyAmount,
            mileStoneDetails[mileStoneId].amount,
            mileStoneDetails[mileStoneId].milestone
        );
    }

    function releasePayToSeller(uint8 mileStoneId)
        external
        onlyRole(ADMIN_ROLE)
        nonReentrant
        whenNotPaused
    {
        require(!withdrawPaused, "Withdrawals paused");
        require(isTokenAssociated, "Token not associated");
        require(mileStoneId < totalMilestones, "Invalid Milestone ID");
        require(
            ORDER_STATUS == OrderStatus.OPEN ||
                ORDER_STATUS == OrderStatus.CLOSED_FOR_BUYER,
            "Order status mismatch"
        );

        // Additional checks to prevent milestone status rollback
        if (mileStoneId > 0) {
            require(
                !mileStoneDetails[mileStoneId].isCheckedForSeller,
                "Milestone already released"
            );
            require(
                mileStoneDetails[mileStoneId - 1].isCheckedForSeller,
                "Previous milestone not released"
            );

            // Ensure we're not trying to release a milestone before its payment is done
            if (ORDER_TYPE == OrderType.SCHEDULED) {
                require(
                    mileStoneDetails[mileStoneId].isCheckedForBuyer,
                    "Buyer hasn't paid this milestone"
                );
            }
        } else {
            require(
                !mileStoneDetails[mileStoneId].isCheckedForSeller,
                "Milestone already released"
            );

            // For first milestone in scheduled payment, ensure it's paid
            if (ORDER_TYPE == OrderType.SCHEDULED) {
                require(
                    mileStoneDetails[mileStoneId].isCheckedForBuyer,
                    "Buyer hasn't paid first milestone"
                );
            }
        }

        // For ESCROW type, ensure full payment is done
        if (ORDER_TYPE == OrderType.ESCROW) {
            require(
                ORDER_STATUS == OrderStatus.CLOSED_FOR_BUYER,
                "Buyer hasn't completed full payment"
            );
        }

        uint256 payAmount = (mileStoneDetails[mileStoneId].amount *
            SELLER_PERCENTAGE) / PERCENTAGE_BASE;
        uint256 royaltyAmount = (mileStoneDetails[mileStoneId].amount *
            ROYALTY_PERCENTAGE) / PERCENTAGE_BASE;

        IERC20 token = IERC20(TOKEN_ADDRESS);
        bool success = token.transfer(sellerAddress, payAmount);
        require(success, "Transfer to seller failed");

        // Mark milestone as released - this cannot be undone
        mileStoneDetails[mileStoneId].isCheckedForSeller = true;
        sellerPaymentReleaseMileStone = mileStoneDetails[mileStoneId].milestone;

        if (mileStoneId == totalMilestones - 1) {
            ORDER_STATUS = OrderStatus.CLOSED;

            if (buyerDiscountValue > 0) {
                success = token.transfer(buyerAddress, buyerDiscountValue);
                require(success, "Discount transfer failed");
                emit BuyerDiscountApplied(
                    buyerAddress,
                    buyerDiscountValue,
                    block.timestamp
                );
            }

            uint256 balance = token.balanceOf(address(this));
            if (balance > 0) {
                success = token.transfer(royaltyReceiverAddress, balance);
                require(success, "Royalty transfer failed");
                emit RoyaltyWithdrawn(
                    royaltyReceiverAddress,
                    balance,
                    block.timestamp
                );
            }
        }

        emit PaymentReleased(
            msg.sender,
            mileStoneId,
            payAmount,
            royaltyAmount,
            mileStoneDetails[mileStoneId].amount,
            mileStoneDetails[mileStoneId].milestone
        );
    }

    function negotiateLastMileStone(uint256 _amount)
        external
        onlyRole(ADMIN_ROLE)
    {
        require(
            ORDER_STATUS == OrderStatus.OPEN ||
                ORDER_STATUS == OrderStatus.CLOSED_FOR_BUYER,
            "Order closed"
        );
        require(
            !mileStoneDetails[totalMilestones - 1].isCheckedForSeller,
            "Payment already sent"
        );
        require(
            !mileStoneDetails[totalMilestones - 1].isCheckedForBuyer ||
                ORDER_TYPE == OrderType.ESCROW,
            "Milestone already paid"
        );
        require(
            _amount < mileStoneDetails[totalMilestones - 1].amount,
            "Amount too high"
        );

        if (
            mileStoneDetails[totalMilestones - 1].isCheckedForBuyer ||
            (ORDER_TYPE == OrderType.ESCROW &&
                ORDER_STATUS == OrderStatus.CLOSED_FOR_BUYER)
        ) {
            buyerDiscountValue =
                mileStoneDetails[totalMilestones - 1].amount -
                _amount;
        }

        mileStoneDetails[totalMilestones - 1].amount = _amount;
        emit MilestoneNegotiated(
            msg.sender,
            _amount,
            buyerDiscountValue,
            block.timestamp
        );
    }

    function raiseDispute() external {
        require(
            hasRole(BUYER_ROLE, msg.sender) ||
                hasRole(SELLER_ROLE, msg.sender) ||
                hasRole(ADMIN_ROLE, msg.sender),
            "Unauthorized"
        );
        emit DisputeRaised(
            msg.sender,
            block.timestamp,
            buyerInstallmentMileStone,
            sellerPaymentReleaseMileStone
        );
    }

    function cancelOrder() external onlyRole(ADMIN_ROLE) nonReentrant {
        require(ORDER_STATUS != OrderStatus.CLOSED, "Order closed");
        require(ORDER_STATUS != OrderStatus.REFUND_BUYER, "Already cancelled");

        IERC20 token = IERC20(TOKEN_ADDRESS);
        uint256 balance = token.balanceOf(address(this));
        require(balance > 0, "No funds");

        bool success = token.transfer(buyerAddress, balance);
        require(success, "Refund failed");

        ORDER_STATUS = OrderStatus.REFUND_BUYER;
        emit OrderCancelled(msg.sender, balance, buyerAddress, block.timestamp);
    }

    function setWithdrawPaused(bool _paused) external onlyRole(ADMIN_ROLE) {
        withdrawPaused = _paused;
        emit WithdrawPaused(msg.sender, _paused);
    }

    function _authorizeUpgrade(address newImplementation)
        internal
        override
        onlyRole(DEFAULT_ADMIN_ROLE)
    {}

    // View functions
    function getBuyerMileStone() external view returns (MileStone) {
        return buyerInstallmentMileStone;
    }

    function getSellerPaymentRelease() external view returns (MileStone) {
        return sellerPaymentReleaseMileStone;
    }

    function getOrderStatus() external view returns (OrderStatus) {
        return ORDER_STATUS;
    }

    function getOrderDetails()
        external
        view
        returns (
            MileStone buyerMileStone,
            MileStone sellerMileStone,
            OrderStatus status,
            OrderType orderType,
            MileStoneDetails[] memory milestones
        )
    {
        return (
            buyerInstallmentMileStone,
            sellerPaymentReleaseMileStone,
            ORDER_STATUS,
            ORDER_TYPE,
            mileStoneDetails
        );
    }

    function getMilestoneDetails(uint8 milestoneId)
        external
        view
        returns (MileStoneDetails memory)
    {
        require(milestoneId < totalMilestones, "Invalid ID");
        return mileStoneDetails[milestoneId];
    }

    function getAllMilestones()
        external
        view
        returns (MileStoneDetails[] memory)
    {
        return mileStoneDetails;
    }

    function getTokenBalance() external view returns (uint256) {
        return
            isTokenAssociated
                ? IERC20(TOKEN_ADDRESS).balanceOf(address(this))
                : 0;
    }
}
