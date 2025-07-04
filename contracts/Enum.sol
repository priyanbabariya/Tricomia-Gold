// SPDX-License-Identifier: MIT

pragma solidity ^0.8.28;

enum SellerPaymentMileStoneStutes {
    ORDER_CONFIRM_EXPORT_COA,
    LOGISTICS_PICKUP_VERIFY,
    CUSTOMS_CLEARANCE,
    DELIVERY_CONFIRM_IMPORT_COA
}

enum InstallmentMileStone {
    FULL_PAYMENT,
    ORDER_CONFIRM_EXPORT_COA,
    LOGISTICS_PICKUP_VERIFY,
    CUSTOMS_CLEARANCE,
    DELIVERY_CONFIRM_IMPORT_COA
}

enum OrderStutes {
    OPEN,
    CLOSED,
    DISPUTE
}

enum OrderType {
    ESCROW,
    SCHEDULED
}