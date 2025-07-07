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
    address public USDT_ADDRESS;
    address public USDC_ADDRESS;
    address public OWNER_ADDRESS;
    address public ADMIN_ADDDRESS;
    address public SELLER_ADDRESS;
    address public BUYER_ADDRESS;
    uint256 public ORDER_VALUE;
    OrderType public ORDER_TYPE;
    MileStoneSetStutes public MILESTONE_SET_STUTES;


    MilestoneContrect public mileStoneContrect;
    OrderStutes public ORDER_STUTES;

    MileStone public sellerPaymentReleaseMileStone;
    MileStone public buyerInstallmentMileStone;

    OrderStutes public stutesBeforeDispute;

    struct MileStoneDetails {
        MileStone milestone;
        uint256 amount;
        uint8 amountPr;
        uint256 startTime;
        uint256 endTime;
        bool completedFromBuyerSide;
        bool completedFromSellerSide;
        bool isCheckedForBuyer;
        bool isCheckedForSeller;
    }

    struct MilestoneParms {
        uint8 amountPr;
        uint256 startTime;
        uint256 endTime;
    }

    mapping(uint8 => MileStoneDetails) public mileStoneDetails;

    function initialize(
        address _usdtAddress,
        address _usdcAddress,
        address _adminAddress,
        address _buyerAdress,
        address _sellerAddress,
        uint256 _orderValue,
        OrderType _orderType
    ) public initializer {
        require(_usdtAddress != address(0), "Invalid Usdt address");
        require(_usdcAddress != address(0), "Invalid Usdc address");
        require(_adminAddress != address(0), "Invalid Admin address");
        require(_buyerAdress != address(0), "Invalid Buyer address");
        require(_sellerAddress != address(0), "Invalid Seller addess");
        require(_orderValue != 0 , "order value can not be 0");
        // ❓ is there any need to set max limite of order value;

        // @noitec Overflow problem in _order_value (there is need to set max value of order because unit256 can handle a large number but erc20 transfer is not able to handle that much of big number witch can cause a bug); i suggest that we should 

        // @ as we use usdc and usdt witch is 6 decimal number for that 1e17 (100 trillion usdc / usdt) will be a safe number


        __Ownable_init(msg.sender);
        USDT_ADDRESS = _usdtAddress;
        USDC_ADDRESS = _usdcAddress;
        OWNER_ADDRESS = msg.sender;
        ADMIN_ADDDRESS = _adminAddress;
        BUYER_ADDRESS = _buyerAdress;
        SELLER_ADDRESS = _sellerAddress;
        ORDER_VALUE = _orderValue;
        ORDER_TYPE = _orderType;
        ORDER_STUTES = OrderStutes.OPEN;
        MILESTONE_SET_STUTES = MileStoneSetStutes.MileStoneNotSet;

        mileStoneContrect = new MilestoneContrect();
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

    event MileStoneNegotiate(
        uint256 amount,
        uint256 time
    );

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

    function escrowFullPay(address _token_address) public onlyBuyer {
        require(
            ORDER_STUTES == OrderStutes.OPEN,
            "Unable to prosess due to mismatch of Order Stutes"
        );
        require(ORDER_TYPE == OrderType.ESCROW, "payment method is not escrow");
        require(
            _token_address == USDC_ADDRESS || _token_address == USDT_ADDRESS,
            "Invalid token address"
        );

        uint256 payAmount = (ORDER_VALUE * 985) / 1000;
        uint256 royaltyAmount = (ORDER_VALUE * 15) / 1000;

       bool isSecuess = IERC20(_token_address).transferFrom(msg.sender , address(this) , ORDER_VALUE);

        require(
            isSecuess,
            "transtion failed please try again"
        );

        ORDER_STUTES = OrderStutes.CLOSED_FOR_BUYER;
        buyerInstallmentMileStone = MileStone.FULL_PAYMENT;

        emit PaymentDetail(
            OrderType.ESCROW,
            MileStone.FULL_PAYMENT,
            payAmount,
            royaltyAmount,
            ORDER_VALUE,
            _token_address
        );
    }

    function EscrowScheduledPay(
        address _token_address,
        uint8 mileStoneId
    ) public onlyBuyer {
        require(mileStoneId >= 0 && mileStoneId < 4, "Invalid MileStone Id");
        require(
            ORDER_STUTES == OrderStutes.OPEN,
            "Unable to prosess due to mismatch of Order Stutes"
        );
        require(
            MILESTONE_SET_STUTES == MileStoneSetStutes.MileStoneSet,
            "Mile Stone has not been seted unable to prosess"
        );
        require(
            ORDER_TYPE == OrderType.SCHEDULED,
            "unable to prosse due to mismatch of Oredr Type"
        );
        require(
            _token_address == USDC_ADDRESS || _token_address == USDT_ADDRESS,
            "Invalid token address"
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

        uint256 payAmount = (mileStoneDetails[mileStoneId].amount * 985) / 1000;
        uint256 royaltyAmount = (mileStoneDetails[mileStoneId].amount * 15) / 1000;

        bool isSecuess = IERC20(_token_address).transferFrom(msg.sender , address(this) , mileStoneDetails[mileStoneId].amount);

        require(
            isSecuess,
            "transtion failed please try again"
        );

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
            _token_address
        );
    }

    function relesePayToSeller(
        uint8 mileStoneId,
        address _token_address
    ) public onlyAdmin onlyOwner {
        require(mileStoneId >= 0 && mileStoneId < 4, "Invalid MileStone Id");
        require(
            _token_address == USDC_ADDRESS || _token_address == USDT_ADDRESS,
            "Invalid token address"
        );
        require(
            ORDER_STUTES == OrderStutes.OPEN ||
                ORDER_STUTES == OrderStutes.CLOSED_FOR_BUYER,
            "Unable to prosess due to mismatch of Order Stutes"
        );
        require(
            MILESTONE_SET_STUTES == MileStoneSetStutes.MileStoneSet,
            "Mile Stone has not been seted unable to prosess"
        );

        if (mileStoneId != 0) {
            require(
                !mileStoneDetails[mileStoneId].isCheckedForSeller &&
                    mileStoneDetails[mileStoneId - 1].isCheckedForSeller,
                "Invalid mileStone"
            );
        } else {
            require(
                !mileStoneDetails[mileStoneId].isCheckedForSeller,
                "Invalid milestone"
            );
        }

        uint256 payAmount = (mileStoneDetails[mileStoneId].amount * 985) / 1000;
        uint256 royaltyAmount = (mileStoneDetails[mileStoneId].amount * 15) /
            1000;

        bool isSecuess = IERC20(_token_address).transferFrom(address(this) , msg.sender , payAmount);


        require(
            isSecuess,
            "transtion failed please try again"
        );

        mileStoneDetails[mileStoneId].isCheckedForSeller = true;
        sellerPaymentReleaseMileStone = mileStoneDetails[mileStoneId].milestone;

        if (mileStoneId == 3) {
            ORDER_STUTES = OrderStutes.CLOSED;
        }

        emit SellerPaymentReleseDetail(
            payAmount,
            royaltyAmount,
            mileStoneDetails[mileStoneId].amount,
            mileStoneDetails[mileStoneId].milestone,
            _token_address
        );
    }

    function createMileStone(
        MilestoneParms memory _orderConfirmExportCoa,
        MilestoneParms memory _logisticsPickupVerify,
        MilestoneParms memory _customsClearance,
        MilestoneParms memory _deliveryConfirmImportCoa
    ) public onlyAdmin onlyOwner {
        require(
            ORDER_STUTES == OrderStutes.OPEN,
            "Unable to prosess due to mismatch of Order Stutes"
        );
        require(
            ORDER_TYPE != OrderType.ESCROW,
            "you can't set any milestone into full pay contrect"
        );
        require(
            MILESTONE_SET_STUTES == MileStoneSetStutes.MileStoneNotSet,
            "milestone has been alrady set you can't modify it"
        );
        require(
            _orderConfirmExportCoa.amountPr > 0 &&
                _logisticsPickupVerify.amountPr > 0 &&
                _customsClearance.amountPr > 0 &&
                _deliveryConfirmImportCoa.amountPr > 0,
            "percantage amount should be greter then zero"
        );
        require(
            _orderConfirmExportCoa.amountPr +
                _logisticsPickupVerify.amountPr +
                _customsClearance.amountPr +
                _deliveryConfirmImportCoa.amountPr ==
                100,
            "Wronge dividation of percentage"
        );
        require(
            _orderConfirmExportCoa.startTime > block.timestamp &&
                _logisticsPickupVerify.startTime > block.timestamp &&
                _customsClearance.startTime > block.timestamp &&
                _deliveryConfirmImportCoa.startTime > block.timestamp &&
                _orderConfirmExportCoa.endTime > block.timestamp &&
                _logisticsPickupVerify.endTime > block.timestamp &&
                _customsClearance.endTime > block.timestamp &&
                _deliveryConfirmImportCoa.endTime > block.timestamp,
            "Invalid time line"
        );
        require(
            _orderConfirmExportCoa.endTime > _orderConfirmExportCoa.startTime &&
                _logisticsPickupVerify.endTime >
                _logisticsPickupVerify.startTime &&
                _customsClearance.endTime > _customsClearance.startTime &&
                _deliveryConfirmImportCoa.endTime >
                _deliveryConfirmImportCoa.startTime,
            "every milestones end time should be greter then start start endTime"
        );

        uint256 orderConfirmExportCoaValue = (ORDER_VALUE *
            _orderConfirmExportCoa.amountPr) * 100;
        uint256 logisticsPickupVerifyValue = (ORDER_VALUE *
            _logisticsPickupVerify.amountPr) * 100;
        uint256 customsClearanceValue = (ORDER_VALUE *
            _customsClearance.amountPr) * 100;
        uint256 deliveryConfirmImportCoaValue = (ORDER_VALUE *
            _deliveryConfirmImportCoa.amountPr) * 100;

        mileStoneDetails[0] = MileStoneDetails(
            MileStone.ORDER_CONFIRM_EXPORT_COA,
            orderConfirmExportCoaValue,
            _orderConfirmExportCoa.amountPr,
            _orderConfirmExportCoa.startTime,
            _orderConfirmExportCoa.endTime,
            false,
            false,
            false,
            false
        );
        mileStoneDetails[1] = MileStoneDetails(
            MileStone.LOGISTICS_PICKUP_VERIFY,
            logisticsPickupVerifyValue,
            _logisticsPickupVerify.amountPr,
            _logisticsPickupVerify.startTime,
            _logisticsPickupVerify.endTime,
            false,
            false,
            false,
            false
        );
        mileStoneDetails[2] = MileStoneDetails(
            MileStone.CUSTOMS_CLEARANCE,
            customsClearanceValue,
            _customsClearance.amountPr,
            _customsClearance.startTime,
            _customsClearance.endTime,
            false,
            false,
            false,
            false
        );
        mileStoneDetails[3] = MileStoneDetails(
            MileStone.DELIVERY_CONFIRM_IMPORT_COA,
            deliveryConfirmImportCoaValue,
            _deliveryConfirmImportCoa.amountPr,
            _deliveryConfirmImportCoa.startTime,
            _deliveryConfirmImportCoa.endTime,
            false,
            false,
            false,
            false
        );

        MILESTONE_SET_STUTES = MileStoneSetStutes.MileStoneSet;

        emit MileStoneCreated(
            mileStoneDetails[0],
            mileStoneDetails[1],
            mileStoneDetails[2],
            mileStoneDetails[3]
        );
    }

    function negotiateLastMileStone(
        uint256 _amount
    ) public onlyAdmin onlyOwner {
        require(ORDER_STUTES != OrderStutes.CLOSED, "Order is Closed");
        require(
            ORDER_TYPE == OrderType.SCHEDULED,
            "Order is Full pay no milestone needed"     
        );
        require(
            MILESTONE_SET_STUTES == MileStoneSetStutes.MileStoneSet,
            "milestone is not seted"
        );

        // ❓ Should we allow milestone amounts to be 0?
        // In cases where both parties agree to skip the milestone,
        // a 0 amount might be valid.

        mileStoneDetails[3].amount = _amount;

        emit MileStoneNegotiate(_amount , block.timestamp);
    }

    // function raiseDispute() public {

    //     require(ORDER_STUTES != OrderStutes.DISPUTE , "unable to raiseDispute");

    //     // ❓ can user raise dispute after close of order if no then we need to prevaent user from access this function while orderStutes is CLOSE

    //     stutesBeforeDispute = ORDER_STUTES;

    //     emit DisputeRised(
    //         msg.sender,
    //         block.timestamp,
    //         buyerInstallmentMileStone,
    //         sellerPaymentReleaseMileStone
    //     );
    // }

    function _authorizeUpgrade(
        address newImplementation
    ) internal override onlyOwner {}

    function getBuyerMileStone() public view onlyAdmin returns (MileStone) {
        return buyerInstallmentMileStone;
    }

    function getSellerPaymentRelease() public view returns (MileStone) {
        return sellerPaymentReleaseMileStone;
    }

    // function withDrawRoyaltyAmount() public onlyAdmin onlyOwner {
    //     require(ORDER_STUTES == OrderStutes.CLOSED && ORDER_STUTES != OrderStutes.REFUND_BUYER , "unable to withdraw royalty");
    //     require(ORDER_STUTES != OrderStutes.ROYALTY_WITHDRAWED , "Royalty has been already withdrawed");

    //     // ❓ is there any need to check royalty amount hear

        

    //     // IHederaTokenService(USDC_ADDRESS).transferFrom(USDC_ADDRESS , address(this), OWNER_ADDRESS , );

    //     // require();

    // }


    // this code is writen for testing pupose 

    struct ReturnValue {
        MileStone buyerInstallmentMileStone;
        MileStone sellerPaymentReleaseMileStone;
        OrderStutes orderStures;
        OrderType orderType;
        MileStoneSetStutes mileStonSetStutes;
        OrderStutes stutesBeforeDispute;
    }

    function returnValue() public returns(ReturnValue memory) {
        return ReturnValue(buyerInstallmentMileStone , sellerPaymentReleaseMileStone, ORDER_STUTES, ORDER_TYPE ,  MILESTONE_SET_STUTES  , stutesBeforeDispute);
    }
}