// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @title Escrow Enumerations
 * @dev Contains all enum types used across the escrow system
 */
library EscrowEnums {
    /**
     * @dev Order status lifecycle:
     * OPEN -> CLOSED_FOR_BUYER -> CLOSED
     * or OPEN -> REFUND_BUYER if cancelled
     */
    enum OrderStatus {
        OPEN,            // Order is active
        CLOSED_FOR_BUYER, // Buyer completed payments
        CLOSED,          // Order fully completed
        REFUND_BUYER     // Order cancelled, buyer refunded
    }

    /**
     * @dev Payment types:
     * INSTALLMENT - Pay per milestone
     * FULL_PAYMENT - Pay entire amount upfront
     */
    enum OrderType {
        INSTALLMENT,
        FULL_PAYMENT
    }

    /**
     * @dev Milestone states:
     * INIT -> FUNDED -> RELEASED -> PAID
     * (Irreversible progression)
     */
    enum MilestoneStatus {
        INIT,       // Milestone created but not funded
        FUNDED,     // Buyer has deposited funds
        RELEASED,   // Admin released to seller
        PAID        // Funds fully distributed
    }

   enum OrderMode {
        SINGLE,
        RECURRING
    }
}