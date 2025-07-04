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
    uint256 public ORDER_VALUE;
    OrderType public ORDER_TYPE;

    uint8 public orderConfirmExportCoaForBuyer;
    uint8 public logisticsPickupVerifyForBuyer;
    uint8 public customsClearanceForBuyer;
    uint8 public deliveryConfirmImportCoaForBuyer;

    uint8 public orderConfirmExportCoaForSeller;
    uint8 public logisticsPickupVerifyForSeller;
    uint8 public customsClearanceForSeller;
    uint8 public deliveryConfirmImportCoaForSeller;

    Milestone public mileStoneContrect;
    OrderStutes public ORDER_STUTES;
    SellerPaymentMileStoneStutes public sellerPaymentMileStoneStutes;


    struct MileStoneDetails {
        uint256 amount;
        InstallmentMileStone milestone;
    }

    mapping(string => MileStoneDetails) public mileStoneDetails;


    function initialize(address _usdtAddress , address _usdcAddress , address _adminAddress , address _buyerAdress , address _sellerAddress , uint256 _orderValue , OrderType _orderType) public initializer {
        require(_usdtAddress != address(0) , "Invalid Usdt address");
        require(_usdcAddress != address(0) , "Invalid Usdc address");
        require(_adminAddress != address(0) , "Invalid Admin address");
        require(_buyerAdress != address(0) , "Invalid Buyer address");
        require(_sellerAddress != address(0) , "Invalid Seller addess");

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

        mileStoneContrect  = new Milestone();
    }

    event PaymentDetail(
        OrderType paymentType,
        InstallmentMileStone mileStoneStutes,
        uint256 payAmount,
        uint256 royaltyAmount,
        uint256 totalAmount,
        address tokenAddress
    );

    event SellerPaymentReleseDetail(
        uint256 payAmount,
        uint256 royaltyAmount,
        uint256 totalAmount,
        SellerPaymentMileStoneStutes sellerPaymentMileStoneStutes
    );

    event DisputeRised(
        uint256 time,
        InstallmentMileStone buyerPaymentStutes,
        SellerPaymentMileStoneStutes sellerPaymentStutes
    );

    event DisputeResolved(
        uint256 time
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


    function EscrowFullPay(address _token_address , uint256 _amount) public onlyBuyer {
        require(_token_address == USDC_ADDRESS || _token_address == USDT_ADDRESS , "Invalid token address");
        require(_amount > 0 , "Invalid amount");

        uint256 payAmount = (_amount * 985) / 1000;
        uint256 royaltyAmount = (_amount * 15) / 1000;

        int response = IHederaTokenService(_token_address).transferFrom(_token_address , BUYER_ADDRESS , address(this) , _amount);
        require(response == HederaResponseCodes.SUCCESS , "transtion failed please try again");
        
        mileStoneContrect.initMilStone(ORDER_TYPE);
        emit PaymentDetail(OrderType.ESCROW , InstallmentMileStone.FULL_PAYMENT , payAmount , royaltyAmount , _amount , _token_address);
    }

    function EscrowScheduledPay(address _token_address , uint256 _amount) public onlyBuyer {
        require(_token_address == USDC_ADDRESS || _token_address == USDT_ADDRESS , "Invalid token address");
        require(_amount > 0 , "Invalid amount");
        
        uint256 payAmount = (_amount * 985) / 1000;
        uint256 royaltyAmount = (_amount * 15) / 1000;

        int response = IHederaTokenService(_token_address).transferFrom(_token_address , BUYER_ADDRESS , address(this) , _amount);
        require(response == HederaResponseCodes.SUCCESS , "transtion failed please try again");
        mileStoneContrect.initMilStone(ORDER_TYPE);
        emit PaymentDetail(OrderType.ESCROW , InstallmentMileStone.ORDER_CONFIRM_EXPORT_COA , payAmount , royaltyAmount  , _amount , _token_address);

    }

    function payInstallment(uint256 _amount , InstallmentMileStone _stutes) public onlyBuyer {
        uint256 payAmount = (_amount * 985) / 1000;
        uint256 royaltyAmount = (_amount * 15) / 1000;

        int response = IHederaTokenService(USDC_ADDRESS).transferFrom(USDC_ADDRESS , BUYER_ADDRESS , address(this) , _amount);
        require(response == HederaResponseCodes.SUCCESS , "transtion failed please try again");
        mileStoneContrect.changeMilStoneStutesOfInstallMent(_stutes);
        // emit PaymentDetail(orderType , _stutes, payAmount , royaltyAmount , _amount );
    }

    function relesePayToSeller(SellerPaymentMileStoneStutes _stutes , uint256 _amount) public onlyAdmin {
        uint256 payAmount = (_amount * 985) / 1000;
        uint256 royaltyAmount = (_amount * 15) / 1000;

        int response =IHederaTokenService(USDC_ADDRESS).transferFrom(USDC_ADDRESS , address(this) , SELLER_ADDRESS , payAmount);
        require(response == HederaResponseCodes.SUCCESS , "transtion failed please try again");
        mileStoneContrect.changeMilStoneStutesOfSellerPayment(_stutes);
        emit SellerPaymentReleseDetail(payAmount , royaltyAmount , _amount , _stutes);
    }

    function createMileStoneForBuyerInstallment(uint8 _orderConfirmExportCoa , uint8 _logisticsPickupVerify , uint8 _customsClearance , uint8 _deliveryConfirmImportCoa) public onlyAdmin {
        require(_orderConfirmExportCoa > 0 , "order_Confirm_Export_Coa milestone value can't be 0");
        require(_logisticsPickupVerify > 0 , "logistics_Pickup_Verify milestone value can't be 0");
        require(_customsClearance > 0 , "customs_Clearance milestone value can't be 0");
        require(_deliveryConfirmImportCoa > 0 , "delivery_Confirm_Import_Coa milestone value can't be 0");

        // buyerInstallmentMileStone["ORDER_CONFIRM_EXPORT_COA"] = _orderConfirmExportCoa;
        // buyerInstallmentMileStone["LOGISTICS_PICKUP_VERIFY"] = _logisticsPickupVerify;
        // buyerInstallmentMileStone["CUSTOMS_CLEARANCE"] = _customsClearance;
        // buyerInstallmentMileStone["DELIVERY_CONFIRM_IMPORT_COA"] = _deliveryConfirmImportCoa;
    }

    function raiseDispute() public onlyAdmin {
        InstallmentMileStone buyerPaymentStutes = mileStoneContrect.getInstallMentPaymentMileStone();
        SellerPaymentMileStoneStutes sellerPaymentStutes = mileStoneContrect.getSellerPaymentStutes();

        ORDER_STUTES = OrderStutes.DISPUTE;    

        emit DisputeRised(block.timestamp , buyerPaymentStutes , sellerPaymentStutes);
    }

    function resolveDispute() public onlyAdmin {
        ORDER_STUTES = OrderStutes.OPEN;
        
        emit DisputeResolved(block.timestamp);
    }

        

    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
} 