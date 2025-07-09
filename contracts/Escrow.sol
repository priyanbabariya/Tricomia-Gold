// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

// Uncomment this line to use console.log
import "hardhat/console.sol";
import "./HederaTokenService.sol";
// import "./IHederaTokenService.sol";
import "./MilestoneContrect.sol";
import "./Enum.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract Escrow is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    address constant USDC_ADDRESS = address(0);
    address constant USDT_ADDRESS = address(0);
    address public TOKEN_ADDRESS;
    address public OWNER_ADDRESS;
    address public ADMIN_ADDDRESS;
    address public SELLER_ADDRESS;
    address public BUYER_ADDRESS;
    address public ROYALTY_ADDRESS;
    uint256 public ORDER_VALUE;
    OrderType public ORDER_TYPE;
    uint public buyerDiscountValue;
    bool public isInitedEscrow = false;

    MilestoneContrect public mileStoneContrect;
    OrderStutes public ORDER_STUTES;

    MileStone public sellerPaymentReleaseMileStone;
    MileStone public buyerInstallmentMileStone;

    struct MileStoneDetails {
        MileStone milestone;
        uint256 amount;
        uint8 amountPr;
        bool isInited;
        bool isCheckedForBuyer;
        bool isCheckedForSeller;
    }

    mapping(uint8 => MileStoneDetails) public mileStoneDetails;

    function initialize(
        address _tokenAddress,
        address _adminAddress,
        address _buyerAdress,
        address _sellerAddress,
        address _royaltyAddress,
        uint256 _orderValue,
        OrderType _orderType,
        uint8 _orderConfirmExportCoa,
        uint8 _logisticsPickupVerify,
        uint8 _customsClearance,
        uint8 _deliveryConfirmImportCoa
    ) public initializer {
        // require(
        //     _tokenAddress == USDC_ADDRESS || _tokenAddress == USDT_ADDRESS,
        //     "Invalid Usdt address"
        // );
        require(_adminAddress != address(0), "Invalid Admin address");
        require(_buyerAdress != address(0), "Invalid Buyer address");
        require(_sellerAddress != address(0), "Invalid Seller addess");
        require(_orderValue != 0, "order value can not be 0");

        __Ownable_init(msg.sender);
        TOKEN_ADDRESS = _tokenAddress;
        OWNER_ADDRESS = msg.sender;
        ADMIN_ADDDRESS = _adminAddress;
        BUYER_ADDRESS = _buyerAdress;
        SELLER_ADDRESS = _sellerAddress;
        ROYALTY_ADDRESS = _royaltyAddress;
        ORDER_VALUE = _orderValue;
        ORDER_TYPE = _orderType;
        ORDER_STUTES = OrderStutes.OPEN;

        createMileStone(
            _orderConfirmExportCoa,
            _logisticsPickupVerify,
            _customsClearance,
            _deliveryConfirmImportCoa
        );

        // mileStoneContrect = new MilestoneContrect();
    }

    event PaymentDetail(
        OrderType paymentType,
        MileStone mileStoneStutes,
        uint256 payAmount,
        uint256 royaltyAmount,
        uint256 totalAmount,
        address tokenAddress
    );

    event SellerPaymentReleseDetail(
        uint256 payAmount,
        uint256 royaltyAmount,
        uint256 totalAmount,
        MileStone sellerPaymentMileStoneStutes,
        address tokenAddress
    );

    event DisputeRised(
        address disputeRaiser,
        uint256 time,
        MileStone buyerPaymentStutes,
        MileStone sellerPaymentStutes
    );

    event DisputeResolved(uint256 time);

    event Amount(uint256 amount);

    event MileStoneCreated(
        MileStoneDetails orderConfirmExportCoa,
        MileStoneDetails logisticsPickupVerify,
        MileStoneDetails customsClearance,
        MileStoneDetails deliveryConfirmImportCoa
    );

    event CancledOrder(
        address addressOfcanceler,
        uint256 refundAmount,
        uint256 time
    );

    event MileStoneNegotiate(uint256 amount, uint256 time);

    event RoyaltyWithdrawed(
        address royaltyAddress,
        uint256 amount,
        uint256 time
    );

    event BuyerDiscount(address buyerAddress, uint256 amount, uint256 time);

    modifier onlyAdmin() {
        require(
            msg.sender == ADMIN_ADDDRESS,
            "Only Admin can call this function"
        );
        _;
    }

    modifier onlyBuyer() {
        require(
            msg.sender == BUYER_ADDRESS,
            "Only Buyer can call this function"
        );
        _;
    }

    modifier onlySeller() {
        require(
            msg.sender == SELLER_ADDRESS,
            "Only Seller can call this function"
        );
        _;
    }

    modifier onlyAdminOwner() {
        require(
            msg.sender == ADMIN_ADDDRESS || msg.sender == OWNER_ADDRESS,
            "only admin or seller can call this function"
        );
        _;
    }

    function initPaymentForEscrow() public onlyAdminOwner {
        require(ORDER_TYPE == OrderType.ESCROW, "Order type is not Escrow");
        require(
            ORDER_STUTES == OrderStutes.OPEN,
            "unable to call due to order stutes mismatch"
        );
        require(isInitedEscrow == false , "payment alrady inited");

        isInitedEscrow = true;
    }

    function escrowFullPay() public onlyBuyer {
        require(
            ORDER_STUTES == OrderStutes.OPEN,
            "Unable to prosess due to mismatch of Order Stutes"
        );
        require(ORDER_TYPE == OrderType.ESCROW, "payment method is not escrow");
        require(isInitedEscrow == true , "pyment is not inited");

        uint256 royaltyAmount = (ORDER_VALUE * 15) / 1000;
        uint256 payAmount = ORDER_VALUE + royaltyAmount;

        bool isSecuess = IERC20(TOKEN_ADDRESS).transferFrom(
            msg.sender,
            address(this),
            payAmount
        );

        require(isSecuess, "transtion failed please try again");

        ORDER_STUTES = OrderStutes.CLOSED_FOR_BUYER;
        buyerInstallmentMileStone = MileStone.FULL_PAYMENT;

        emit PaymentDetail(
            OrderType.ESCROW,
            MileStone.FULL_PAYMENT,
            payAmount,
            royaltyAmount,
            ORDER_VALUE,
            TOKEN_ADDRESS
        );
    }

    function initInstallmentForSchdeule(
        uint8 _mileStoneId
    ) public onlyAdminOwner {
        require(
            ORDER_STUTES == OrderStutes.OPEN,
            "Unable to prosess due to mismatch of Order Stutes"
        );
        require(_mileStoneId >= 0 && _mileStoneId < 4, "Invalid MileStone Id");
        require(
            ORDER_TYPE == OrderType.SCHEDULED,
            "unable to prosse due to mismatch of Oredr Type"
        );

        if (_mileStoneId != 0) {
            require(
                !mileStoneDetails[_mileStoneId].isInited &&
                    mileStoneDetails[_mileStoneId - 1].isInited,
                "Invalid MileStone Id"
            );
            require(
                mileStoneDetails[_mileStoneId - 1].isCheckedForBuyer,
                "privios installment is not fullfiled"
            );
        } else {
            require(
                !mileStoneDetails[_mileStoneId].isInited,
                "Invalid MileStone Id"
            );
        }

        mileStoneDetails[_mileStoneId].isInited = true;
    }

    function escrowScheduledPay(uint8 mileStoneId) public onlyBuyer {
        require(
            ORDER_TYPE == OrderType.SCHEDULED,
            "unable to prosse due to mismatch of Oredr Type"
        );
        require(mileStoneId >= 0 && mileStoneId < 4, "Invalid MileStone Id");
        require(
            ORDER_STUTES == OrderStutes.OPEN,
            "Unable to prosess due to mismatch of Order Stutes"
        );
        require(
            mileStoneDetails[mileStoneId].isInited,
            "payment is not inited"
        );

        if (mileStoneId != 0) {
            require(
                !mileStoneDetails[mileStoneId].isCheckedForBuyer &&
                    mileStoneDetails[mileStoneId - 1].isCheckedForBuyer,
                "Invalid mileStone"
            );
        } else {
            require(
                !mileStoneDetails[mileStoneId].isCheckedForBuyer,
                "Invalid milestone"
            );
        }

        uint256 royaltyAmount = (mileStoneDetails[mileStoneId].amount * 15) /
            1000;
        uint256 payAmount = mileStoneDetails[mileStoneId].amount +
            royaltyAmount;

        bool isSecuess = IERC20(TOKEN_ADDRESS).transferFrom(
            msg.sender,
            address(this),
            payAmount
        );

        require(isSecuess, "transtion failed please try again");

        mileStoneDetails[mileStoneId].isCheckedForBuyer = true;

        if (mileStoneId == 3) {
            ORDER_STUTES = OrderStutes.CLOSED_FOR_BUYER;
        }

        buyerInstallmentMileStone = mileStoneDetails[mileStoneId].milestone;

        emit PaymentDetail(
            OrderType.ESCROW,
            MileStone.ORDER_CONFIRM_EXPORT_COA,
            payAmount,
            royaltyAmount,
            mileStoneDetails[mileStoneId].amount,
            TOKEN_ADDRESS
        );
    }

    function relesePayToSeller(uint8 mileStoneId) public onlyAdminOwner {
        require(mileStoneId >= 0 && mileStoneId < 4, "Invalid MileStone Id");
        require(
            ORDER_STUTES == OrderStutes.OPEN ||
                ORDER_STUTES == OrderStutes.CLOSED_FOR_BUYER,
            "Unable to prosess due to mismatch of Order Stutes"
        );

        if (ORDER_TYPE == OrderType.SCHEDULED) {
            require(
                mileStoneDetails[mileStoneId].isCheckedForBuyer,
                "Unable to relase pay buyer did't pay installment as now"
            );
        } else {
            require(
                ORDER_STUTES == OrderStutes.CLOSED_FOR_BUYER,
                "Unable to relase pay buyer did't pay as now"
            );
        }

        if (mileStoneId != 0) {
            require(
                !mileStoneDetails[mileStoneId].isCheckedForSeller &&
                    mileStoneDetails[mileStoneId - 1].isCheckedForSeller,
                "Invalid mileStone"
            );
        } else {
            require(
                !mileStoneDetails[mileStoneId].isCheckedForSeller,
                "Invalid mileStone"
            );
        }

        uint256 payAmount = (mileStoneDetails[mileStoneId].amount * 985) / 1000;
        uint256 royaltyAmount = (mileStoneDetails[mileStoneId].amount * 15) /
            1000;

        bool isSecuess = IERC20(TOKEN_ADDRESS).transferFrom(
            address(this),
            SELLER_ADDRESS,
            payAmount
        );

        require(isSecuess, "transtion failed please try again");

        mileStoneDetails[mileStoneId].isCheckedForSeller = true;
        sellerPaymentReleaseMileStone = mileStoneDetails[mileStoneId].milestone;

        if (mileStoneId == 3) {
            ORDER_STUTES = OrderStutes.CLOSED;

            if (buyerDiscountValue > 0) {
                bool isSecuessBuyerDiscount = IERC20(TOKEN_ADDRESS)
                    .transferFrom(
                        address(this),
                        BUYER_ADDRESS,
                        buyerDiscountValue
                    );
                require(
                    isSecuessBuyerDiscount,
                    "buyer discount transfer failed"
                );

                emit BuyerDiscount(
                    BUYER_ADDRESS,
                    buyerDiscountValue,
                    block.timestamp
                );
            }

            uint256 balance = IERC20(TOKEN_ADDRESS).balanceOf(address(this));

            bool isSecuessRoyalty = IERC20(TOKEN_ADDRESS).transferFrom(
                address(this),
                ROYALTY_ADDRESS,
                balance
            );

            require(isSecuessRoyalty, "royalty transfer failed");

            emit RoyaltyWithdrawed(ROYALTY_ADDRESS, balance, block.timestamp);
        }

        emit SellerPaymentReleseDetail(
            payAmount,
            royaltyAmount,
            mileStoneDetails[mileStoneId].amount,
            mileStoneDetails[mileStoneId].milestone,
            TOKEN_ADDRESS
        );
    }

    function createMileStone(
        uint8 _orderConfirmExportCoa,
        uint8 _logisticsPickupVerify,
        uint8 _customsClearance,
        uint8 _deliveryConfirmImportCoa
    ) public onlyAdminOwner {
        // add require condition
        require(
            _orderConfirmExportCoa > 0 &&
                _logisticsPickupVerify > 0 &&
                _customsClearance > 0 &&
                _deliveryConfirmImportCoa > 0,
            "percantage amount should be greter then zero"
        );

        require(
            _orderConfirmExportCoa +
                _logisticsPickupVerify +
                _customsClearance +
                _deliveryConfirmImportCoa ==
                100,
            "Wronge dividation of percentage"
        );

        uint256 orderConfirmExportCoaValue = (ORDER_VALUE *
            _orderConfirmExportCoa) / 100;
        uint256 logisticsPickupVerifyValue = (ORDER_VALUE *
            _logisticsPickupVerify) / 100;
        uint256 customsClearanceValue = (ORDER_VALUE * _customsClearance) / 100;
        uint256 deliveryConfirmImportCoaValue = (ORDER_VALUE *
            _deliveryConfirmImportCoa) / 100;

        mileStoneDetails[0] = MileStoneDetails(
            MileStone.ORDER_CONFIRM_EXPORT_COA,
            orderConfirmExportCoaValue,
            _orderConfirmExportCoa,
            false,
            false,
            false
        );
        mileStoneDetails[1] = MileStoneDetails(
            MileStone.LOGISTICS_PICKUP_VERIFY,
            logisticsPickupVerifyValue,
            _logisticsPickupVerify,
            false,
            false,
            false
        );
        mileStoneDetails[2] = MileStoneDetails(
            MileStone.CUSTOMS_CLEARANCE,
            customsClearanceValue,
            _customsClearance,
            false,
            false,
            false
        );
        mileStoneDetails[3] = MileStoneDetails(
            MileStone.DELIVERY_CONFIRM_IMPORT_COA,
            deliveryConfirmImportCoaValue,
            _deliveryConfirmImportCoa,
            false,
            false,
            false
        );

        emit MileStoneCreated(
            mileStoneDetails[0],
            mileStoneDetails[1],
            mileStoneDetails[2],
            mileStoneDetails[3]
        );
    }

    function negotiateLastMileStone(uint256 _amount) public onlyAdminOwner {
        require(
            ORDER_STUTES == OrderStutes.OPEN ||
                ORDER_STUTES == OrderStutes.CLOSED_FOR_BUYER,
            "Order is Closed"
        );
        require(
            !mileStoneDetails[3].isCheckedForSeller,
            "unable to negotiate the money has been transfered to seller"
        );

        require(
            _amount < mileStoneDetails[3].amount,
            "negotiate amout should be less then installment amount"
        );

        // check also for escrow

        if (
            mileStoneDetails[3].isCheckedForBuyer ||
            (ORDER_TYPE == OrderType.ESCROW &&
                ORDER_STUTES == OrderStutes.CLOSED_FOR_BUYER)
        ) {
            buyerDiscountValue = mileStoneDetails[3].amount - _amount;
        }

        mileStoneDetails[3].amount = _amount;

        emit MileStoneNegotiate(_amount, block.timestamp);
    }

    function raiseDispute() public {
        emit DisputeRised(
            msg.sender,
            block.timestamp,
            buyerInstallmentMileStone,
            sellerPaymentReleaseMileStone
        );
    }

    function _authorizeUpgrade(
        address newImplementation
    ) internal override onlyOwner {}

    //❓ who should have the autority to call this function

    function getBuyerMileStone() public view returns (MileStone) {
        return buyerInstallmentMileStone;
    }

    function getSellerPaymentRelease() public view returns (MileStone) {
        return sellerPaymentReleaseMileStone;
    }

    function cancleOrder() public onlyAdmin {
        require(
            ORDER_STUTES != OrderStutes.CLOSED,
            "Order is closed you you can't cancle order now"
        );
        require(
            ORDER_STUTES != OrderStutes.REFUND_BUYER,
            "You alrady cancled Order"
        );
        uint256 balance = IERC20(TOKEN_ADDRESS).balanceOf(address(this));

        require(balance > 0, "all money transfered to seller");

        bool isSecuess = IERC20(TOKEN_ADDRESS).transferFrom(
            address(this),
            BUYER_ADDRESS,
            balance
        );

        require(isSecuess, "cancleOrder failed");
        ORDER_STUTES = OrderStutes.REFUND_BUYER;

        emit CancledOrder(msg.sender, balance, block.timestamp);
    }

    // this code is writen for testing pupose

    struct ReturnValue {
        MileStone buyerInstallmentMileStone;
        MileStone sellerPaymentReleaseMileStone;
        OrderStutes orderStures;
        OrderType orderType;
        MileStoneDetails mileStoneDetails1;
        MileStoneDetails mileStoneDetails2;
        MileStoneDetails mileStoneDetails3;
        MileStoneDetails mileStoneDetails4;
    }

    function returnValue() public view returns (ReturnValue memory) {
        return
            ReturnValue(
                buyerInstallmentMileStone,
                sellerPaymentReleaseMileStone,
                ORDER_STUTES,
                ORDER_TYPE,
                mileStoneDetails[0],
                mileStoneDetails[1],
                mileStoneDetails[2],
                mileStoneDetails[3]
            );
    }
}