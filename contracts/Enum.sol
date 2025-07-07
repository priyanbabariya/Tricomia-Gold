// SPDX-License-Identifier: MIT

pragma solidity ^0.8.28;

enum MileStone {
    FULL_PAYMENT,
    ORDER_CONFIRM_EXPORT_COA,
    LOGISTICS_PICKUP_VERIFY,
    CUSTOMS_CLEARANCE,
    DELIVERY_CONFIRM_IMPORT_COA
}

enum OrderStutes {
    OPEN,
    CLOSED_FOR_BUYER,
    CLOSED,
    REFUND_BUYER
}

enum OrderType {
    ESCROW,
    SCHEDULED
}
