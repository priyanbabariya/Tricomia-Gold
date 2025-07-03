// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

// Uncomment this line to use console.log
import "hardhat/console.sol";
import "./HederaTokenService.sol";
import "./IHederaTokenService.sol";
import "./Milestone.sol";
import "./Enum.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract Escrow is  Initializable, UUPSUpgradeable, OwnableUpgradeable {
    
    address public USDT_ADDRESS;
    address public USDC_ADDRESS;
    address public OWNER_ADDRESS;
    address public ADMIN_ADDDRESS;
    address public SELLER_ADDRESS;
    address public BUYER_ADDRESS;

    Milestone public mileStoneContrect;
    OrderStutes public orderStutes;
    OrderType public orderType;
    SellerPaymentMileStoneStutes public sellerPaymentMileStoneStutes;

    function initialize(address _usdtAddress , address _usdcAddress , address _adminAddress , address _buyerAdress , address _sellerAddress) public initializer {
        __Ownable_init(msg.sender);
        USDT_ADDRESS = _usdtAddress;
        USDC_ADDRESS = _usdcAddress;
        OWNER_ADDRESS = msg.sender;
        ADMIN_ADDDRESS = _adminAddress;
        BUYER_ADDRESS = _buyerAdress;
        SELLER_ADDRESS = _sellerAddress;
        mileStoneContrect  = new Milestone();
        orderStutes = OrderStutes.OPEN;
    }

    event PaymentDetail(
        OrderType paymentType,
        InstallmentMileStone mileStoneStutes,
        uint256 payAmount,
        uint256 royaltyAmount,
        uint256 totalAmount
    );

    event SellerPaymentReleseDetail(
        uint256 payAmount,
        uint256 royaltyAmount,
        uint256 totalAmount,
        SellerPaymentMileStoneStutes sellerPaymentMileStoneStutes
    );

    event DisputeRised(
        address raisedBy,
        uint256 time,
        InstallmentMileStone buyerPaymentStutes,
        SellerPaymentMileStoneStutes sellerPaymentStutes
    );

    event Amount (
        uint256 amount
    );


    modifier onlyAdmin {
        require(msg.sender == ADMIN_ADDDRESS , "Only Admin can call this function");
        _;
    }
     
    modifier onlyBuyer {
        require(msg.sender == BUYER_ADDRESS , "Only Buyer can call this function");
        _;
    }

    modifier onlySeller {
        require(msg.sender == SELLER_ADDRESS , "Only Seller can call this function");
        _;
    }


    function sendMoney(uint256 _amount) public payable {
        ( int64 responseCode , uint256 allowanceAmount) =  IHederaTokenService(USDC_ADDRESS).allowance(USDC_ADDRESS, msg.sender , address(this));
        require(allowanceAmount > 1 , "unsuisunt approvel");
        console.log("allowance amount = " , allowanceAmount);
        emit Amount(allowanceAmount);
        IHederaTokenService(USDC_ADDRESS).transferFrom(USDC_ADDRESS , msg.sender , address(this) , _amount);
    }

    function withdraw() public {
        IHederaTokenService(USDC_ADDRESS).transferFrom(USDC_ADDRESS , address(this) , msg.sender  , 100);
    }

    function EscrowFullPay(uint256 _amount) public {
        uint256 payAmount = (_amount * 985) / 1000;
        uint256 royaltyAmount = (_amount * 15) / 1000;

        int response = IHederaTokenService(USDC_ADDRESS).transferFrom(USDC_ADDRESS , BUYER_ADDRESS , address(this) , _amount);
        require(response == HederaResponseCodes.SUCCESS , "transtion failed please try again");
        
        orderType = OrderType.ESCROW;
        mileStoneContrect.initMilStone(orderType);
        emit PaymentDetail(OrderType.ESCROW , InstallmentMileStone.FUll_PAYMENT , payAmount , royaltyAmount , _amount);
    }

    function EscrowScheduledPay(uint256 _amount) public {
        uint256 payAmount = (_amount * 985) / 1000;
        uint256 royaltyAmount = (_amount * 15) / 1000;

        int response = IHederaTokenService(USDC_ADDRESS).transferFrom(USDC_ADDRESS , BUYER_ADDRESS , address(this) , _amount);
        require(response == HederaResponseCodes.SUCCESS , "transtion failed please try again");
        orderType = OrderType.SCHEDULED;
        mileStoneContrect.initMilStone(orderType);
        emit PaymentDetail(OrderType.ESCROW , InstallmentMileStone.ORDER_CONFIRM_EXPORT_COA , payAmount , royaltyAmount  , _amount);

    }

    function payInstallment(uint256 _amount , InstallmentMileStone _stutes) public onlyBuyer {
        uint256 payAmount = (_amount * 985) / 1000;
        uint256 royaltyAmount = (_amount * 15) / 1000;

        int response = IHederaTokenService(USDC_ADDRESS).transferFrom(USDC_ADDRESS , BUYER_ADDRESS , address(this) , _amount);
        require(response == HederaResponseCodes.SUCCESS , "transtion failed please try again");
        mileStoneContrect.changeMilStoneStutesOfInstallMent(_stutes);
        emit PaymentDetail(orderType , _stutes, payAmount , royaltyAmount , _amount);
    }

    function relesePayToSeller(SellerPaymentMileStoneStutes _stutes , uint256 _amount) public onlyAdmin {
        uint256 payAmount = (_amount * 985) / 1000;
        uint256 royaltyAmount = (_amount * 15) / 1000;

        int response =IHederaTokenService(USDC_ADDRESS).transferFrom(USDC_ADDRESS , address(this) , SELLER_ADDRESS , payAmount);
        require(response == HederaResponseCodes.SUCCESS , "transtion failed please try again");
        mileStoneContrect.changeMilStoneStutesOfSellerPayment(_stutes);
        emit SellerPaymentReleseDetail(payAmount , royaltyAmount , _amount , _stutes);
    }

    function raiseDispute() public {
        InstallmentMileStone buyerPaymentStutes = mileStoneContrect.getInstallMentPaymentMileStone();
        SellerPaymentMileStoneStutes sellerPaymentStutes = mileStoneContrect.getSellerPaymentStutes();

        orderStutes = OrderStutes.DISPUTE;    

        emit DisputeRised(msg.sender , block.timestamp , buyerPaymentStutes , sellerPaymentStutes);
    }

    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
} 