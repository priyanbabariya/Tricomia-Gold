const {
  time,
  loadFixture,
} = require("@nomicfoundation/hardhat-toolbox/network-helpers");
const { anyValue } = require("@nomicfoundation/hardhat-chai-matchers/withArgs");
const { expect, should } = require("chai");
const { ethers, upgrades } = require("hardhat");
const {
  Client,
  PrivateKey,
  AccountAllowanceApproveTransaction,
} = require("@hashgraph/sdk");
const axios = require("axios");

describe("Escrow", function () {
  let escrow;
  let factoryContrect;
  let myAc;
  let myToken;
  let owner, admin, buyer, seller, royaltyAddress, bytes;

  const init = async (
    orderType,
    milestoneCount,
    recurringAmount,
    orderMode
  ) => {
    const MyToken = await ethers.getContractFactory("MyToken");
    myToken = await MyToken.deploy();
    await myToken.waitForDeployment();

    [owner, admin, buyer, seller, royaltyAddress] = await ethers.getSigners();
    [royaltyAddress] = await ethers.getSigners();

    const Escrow = await ethers.getContractFactory("Escrow");

    escrow = await upgrades.deployProxy(
      Escrow,
      [
        myToken.target,
        admin.address,
        admin.address,
        buyer.address,
        seller.address,
        royaltyAddress.address,
        orderType,
        milestoneCount,
        recurringAmount,
        orderMode,
        "hello_world",
      ],
      { initializer: "initialize" }
    );
    await escrow.waitForDeployment();

    console.log("escrow contract deployed on ", escrow.target);
  };

  it("should check makeFullPayment in non recurring Status", async () => {
    await init(1, 4, 0, 0);

    const milestoneInfo = [
      [
        "d8afadc5-942d-4cd4-aab1-b11fd0db51e6",
        "ORDER_CONFIRMATION",
        100,
        102,
        98,
        4,
        0,
        0,
        false,
      ],
      [
        "3dbbe16d-088f-4790-afb8-6216167841e6",
        "SHIPMENT_VERIFICATION",
        200,
        204,
        196,
        8,
        0,
        0,
        false,
      ],
      [
        "30b14dd8-b676-4fba-bfc5-e2a88c7c334c",
        "CUSTOMS_CLEARANCE",
        50,
        51,
        49,
        2,
        0,
        0,
        false,
      ],
      [
        "c90a5611-62c3-4a6b-9405-1a7ab19df2ac",
        "DELIVERY_CONFIRMATION",
        150,
        153,
        147,
        6,
        0,
        0,
        false,
      ],
    ];

    const initRoyaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    await escrow.connect(admin).createMilestones(milestoneInfo);
    await myToken.connect(buyer).mintToken(510);
    await myToken
      .connect(buyer)
      .approve(escrow.target, ethers.parseEther("510"));

    await escrow
      .connect(buyer)
      .makeFullPayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

    const escrowBalance = await myToken.balanceOf(escrow.target);
    const buyerBalance = await myToken.balanceOf(buyer.address);
    const sellerBalance = await myToken.balanceOf(seller.address);
    const royaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    console.log("Escrow balance =", escrowBalance);
    console.log("Buyer balance =", buyerBalance);
    console.log("Seller balance =", sellerBalance);
    console.log("Royalty balance =", royaltyBalance);

    const escrowExpectBalance =
      milestoneInfo[0][3] +
      milestoneInfo[1][3] +
      milestoneInfo[2][3] +
      milestoneInfo[3][3] -
      milestoneInfo[0][3];

    const sellerExpectBalance = milestoneInfo[0][4];

    const royaltyExpectBalance =
      Number(initRoyaltyBalance) + milestoneInfo[0][5];

    expect(Number(escrowBalance)).to.eql(escrowExpectBalance);
    expect(Number(buyerBalance)).to.eql(0);
    expect(Number(sellerBalance)).to.eql(sellerExpectBalance);
    expect(Number(royaltyBalance)).to.eql(royaltyExpectBalance);

    await expect(
      escrow
        .connect(buyer)
        .payForMilestone("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    ).to.be.revertedWith("Only for installment orders");

    await expect(
      escrow
        .connect(buyer)
        .makeFullPayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    ).to.be.revertedWith("Payment already made");

    await expect(
      escrow
        .connect(admin)
        .releasePayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    ).to.be.revertedWith("Status cannot be reversed");

    await escrow
      .connect(admin)
      .releasePayment("3dbbe16d-088f-4790-afb8-6216167841e6");

    console.log("makefull paymenrt secuess in non recurring");
  });

  it("should check makeFullPayment in recurring status", async () => {
    await init(1, 4, 50, 1);

    const milestoneInfo = [
      [
        "d8afadc5-942d-4cd4-aab1-b11fd0db51e6",
        "ORDER_CONFIRMATION",
        100,
        92,
        98,
        4,
        10,
        0,
        false,
      ],
      [
        "3dbbe16d-088f-4790-afb8-6216167841e6",
        "SHIPMENT_VERIFICATION",
        200,
        204,
        196,
        8,
        0,
        0,
        false,
      ],
      [
        "30b14dd8-b676-4fba-bfc5-e2a88c7c334c",
        "CUSTOMS_CLEARANCE",
        50,
        51,
        49,
        2,
        0,
        0,
        false,
      ],
      [
        "c90a5611-62c3-4a6b-9405-1a7ab19df2ac",
        "DELIVERY_CONFIRMATION",
        150,
        153,
        147,
        6,
        0,
        0,
        false,
      ],
    ];

    await escrow.connect(admin).createMilestones(milestoneInfo);

    await myToken.connect(buyer).mintToken(560);
    await myToken
      .connect(buyer)
      .approve(escrow.target, ethers.parseEther("560"));

    const initRoyaltyBalance = await myToken.balanceOf(royaltyAddress.address);
    await escrow.connect(admin).cancelOrder(buyer.address, 0);

    // await escrow
    //   .connect(buyer)
    //   .makeFullPayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

    const escrowBalance = await myToken.balanceOf(escrow.target);
    const buyerBalance = await myToken.balanceOf(buyer.address);
    const sellerBalance = await myToken.balanceOf(seller.address);
    const royaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    console.log("Escrow balance =", escrowBalance);
    console.log("Buyer balance =", buyerBalance);
    console.log("Seller balance =", sellerBalance);
    console.log("Royalty balance =", royaltyBalance);

    const escrowExpectBalance =
      milestoneInfo[0][3] +
      milestoneInfo[1][3] +
      milestoneInfo[2][3] +
      milestoneInfo[3][3] +
      40 -
      milestoneInfo[0][3];

    const sellerExpectBalance = milestoneInfo[0][4];

    const royaltyExpectBalance =
      Number(initRoyaltyBalance) + milestoneInfo[0][5];

    // expect(Number(escrowBalance)).to.eql(escrowExpectBalance);
    // expect(Number(buyerBalance)).to.eql(10);
    // expect(Number(sellerBalance)).to.eql(sellerExpectBalance);
    // expect(Number(royaltyBalance)).to.eql(royaltyExpectBalance);

    // await expect(
    //   escrow
    //     .connect(buyer)
    //     .payForMilestone("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    // ).to.be.revertedWith("Only for installment orders");

    // await expect(
    //   escrow
    //     .connect(buyer)
    //     .makeFullPayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    // ).to.be.revertedWith("Payment already made");

    // await expect(
    //   escrow
    //     .connect(admin)
    //     .releasePayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    // ).to.be.revertedWith("Status cannot be reversed");

    // await escrow
    //   .connect(admin)
    //   .releasePayment("3dbbe16d-088f-4790-afb8-6216167841e6");

    console.log("makefull payment secuess in recurring state");
  });

  it("should check releasePayment of non recurring status", async () => {
    await init(1, 4, 0, 0);

    const milestoneInfo = [
      [
        "d8afadc5-942d-4cd4-aab1-b11fd0db51e6",
        "ORDER_CONFIRMATION",
        100,
        102,
        98,
        4,
        0,
        0,
        false,
      ],
      [
        "3dbbe16d-088f-4790-afb8-6216167841e6",
        "SHIPMENT_VERIFICATION",
        200,
        204,
        196,
        8,
        0,
        0,
        false,
      ],
      [
        "30b14dd8-b676-4fba-bfc5-e2a88c7c334c",
        "CUSTOMS_CLEARANCE",
        50,
        51,
        49,
        2,
        0,
        0,
        false,
      ],
      [
        "c90a5611-62c3-4a6b-9405-1a7ab19df2ac",
        "DELIVERY_CONFIRMATION",
        150,
        153,
        147,
        6,
        0,
        0,
        false,
      ],
    ];

    await escrow.connect(admin).createMilestones(milestoneInfo);

    await myToken.connect(buyer).mintToken(510);
    await myToken
      .connect(buyer)
      .approve(escrow.target, ethers.parseEther("510"));

    const initRoyaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    await escrow
      .connect(buyer)
      .makeFullPayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

    await expect(
      escrow
        .connect(admin)
        .releasePayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    ).to.be.revertedWith("Status cannot be reversed");

    await escrow
      .connect(admin)
      .releasePayment("3dbbe16d-088f-4790-afb8-6216167841e6");

    await escrow
      .connect(admin)
      .releasePayment("30b14dd8-b676-4fba-bfc5-e2a88c7c334c");

    await expect(
      escrow
        .connect(admin)
        .releasePayment("30b14dd8-b676-4fba-bfc5-e2a88c7c334c")
    ).to.be.revertedWith("Status cannot be reversed");

    await escrow
      .connect(admin)
      .releasePayment("c90a5611-62c3-4a6b-9405-1a7ab19df2ac");

    const escrowBalance = await myToken.balanceOf(escrow.target);
    const buyerBalance = await myToken.balanceOf(buyer.address);
    const sellerBalance = await myToken.balanceOf(seller.address);
    const royaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    console.log("Escrow balance =", escrowBalance);
    console.log("Buyer balance =", buyerBalance);
    console.log("Seller balance =", sellerBalance);
    console.log("Royalty balance =", royaltyBalance);

    const sellerExpectBalance =
      milestoneInfo[0][4] +
      milestoneInfo[1][4] +
      milestoneInfo[2][4] +
      milestoneInfo[3][4];

    const royaltyExpectBalance =
      Number(initRoyaltyBalance) +
      milestoneInfo[0][5] +
      milestoneInfo[1][5] +
      milestoneInfo[2][5] +
      milestoneInfo[3][5];

    expect(Number(escrowBalance)).to.eql(0);
    expect(Number(buyerBalance)).to.eql(0);
    expect(Number(sellerBalance)).to.eql(sellerExpectBalance);
    expect(Number(royaltyBalance)).to.eql(royaltyExpectBalance);
  });

  it("should check releasePayment of recurring status in full payment", async () => {
    await init(1, 4, 50, 1);

    const milestoneInfo = [
      [
        "d8afadc5-942d-4cd4-aab1-b11fd0db51e6",
        "ORDER_CONFIRMATION",
        100,
        92,
        98,
        4,
        10,
        0,
        false,
      ],
      [
        "3dbbe16d-088f-4790-afb8-6216167841e6",
        "SHIPMENT_VERIFICATION",
        200,
        204,
        196,
        8,
        0,
        0,
        false,
      ],
      [
        "30b14dd8-b676-4fba-bfc5-e2a88c7c334c",
        "CUSTOMS_CLEARANCE",
        50,
        51,
        49,
        2,
        0,
        0,
        false,
      ],
      [
        "c90a5611-62c3-4a6b-9405-1a7ab19df2ac",
        "DELIVERY_CONFIRMATION",
        150,
        153,
        147,
        6,
        0,
        0,
        false,
      ],
    ];

    await escrow.connect(admin).createMilestones(milestoneInfo);

    await myToken.connect(buyer).mintToken(550);
    await myToken
      .connect(buyer)
      .approve(escrow.target, ethers.parseEther("550"));

    const initRoyaltyBalance = await myToken.balanceOf(royaltyAddress.address);
    const escrowBalanc2 = await myToken.balanceOf(buyer.address);
    console.log("escrowBalanc2", escrowBalanc2);

    await escrow
      .connect(buyer)
      .makeFullPayment();
    const escrowBalanc3 = await myToken.balanceOf(buyer.address);
    console.log("escrowBalanc2", escrowBalanc3);
    // await expect(
    //   escrow
    //     .connect(admin)
    //     .releasePayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    // ).to.be.revertedWith("Status cannot be reversed");

    await escrow
      .connect(admin)
      .releasePayment("3dbbe16d-088f-4790-afb8-6216167841e6");

    // await escrow
    //   .connect(admin)
    //   .releasePayment("30b14dd8-b676-4fba-bfc5-e2a88c7c334c");

    // await expect(
    //   escrow
    //     .connect(admin)
    //     .releasePayment("30b14dd8-b676-4fba-bfc5-e2a88c7c334c")
    // ).to.be.revertedWith("Status cannot be reversed");

    // await escrow
    //   .connect(admin)
    //   .releasePayment("c90a5611-62c3-4a6b-9405-1a7ab19df2ac");

      await escrow.connect(admin).cancelOrder(buyer.address, 1);

      console.log("cancle order secuessfull")

    const escrowBalance = await myToken.balanceOf(escrow.target);
    const buyerBalance = await myToken.balanceOf(buyer.address);
    const sellerBalance = await myToken.balanceOf(seller.address);
    const royaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    console.log("Escrow balance =", escrowBalance);
    console.log("Buyer balance =", buyerBalance);
    console.log("Seller balance =", sellerBalance);
    console.log("Royalty balance =", royaltyBalance);

    const sellerExpectBalance =
      milestoneInfo[0][4] +
      milestoneInfo[1][4] +
      milestoneInfo[2][4] +
      milestoneInfo[3][4];

    const royaltyExpectBalance =
      Number(initRoyaltyBalance) +
      milestoneInfo[0][5] +
      milestoneInfo[1][5] +
      milestoneInfo[2][5] +
      milestoneInfo[3][5];

    expect(Number(escrowBalance)).to.eql(0);
    expect(Number(buyerBalance)).to.eql(40);
    expect(Number(sellerBalance)).to.eql(sellerExpectBalance);
    expect(Number(royaltyBalance)).to.eql(royaltyExpectBalance);
  });

  it("should check payForMilestone function in non recurring", async () => {
    await init(0, 4, 0, 0);

    const milestoneInfo = [
      [
        "d8afadc5-942d-4cd4-aab1-b11fd0db51e6",
        "ORDER_CONFIRMATION",
        100,
        102,
        98,
        4,
        0,
        0,
        false,
      ],
      [
        "3dbbe16d-088f-4790-afb8-6216167841e6",
        "SHIPMENT_VERIFICATION",
        200,
        204,
        196,
        8,
        0,
        0,
        false,
      ],
      [
        "30b14dd8-b676-4fba-bfc5-e2a88c7c334c",
        "CUSTOMS_CLEARANCE",
        50,
        51,
        49,
        2,
        0,
        0,
        false,
      ],
      [
        "c90a5611-62c3-4a6b-9405-1a7ab19df2ac",
        "DELIVERY_CONFIRMATION",
        150,
        153,
        147,
        6,
        0,
        0,
        false,
      ],
    ];

    await escrow.connect(admin).createMilestones(milestoneInfo);

    await myToken.connect(buyer).mintToken(510);
    await myToken
      .connect(buyer)
      .approve(escrow.target, ethers.parseEther("510"));

    const initRoyaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    await escrow
      .connect(buyer)
      .payForMilestone("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

    await expect(
      escrow
        .connect(buyer)
        .payForMilestone("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    ).to.be.revertedWith("Invalid status");

    await expect(
      escrow
        .connect(buyer)
        .makeFullPayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    ).to.be.revertedWith("Only for full payment");

    await escrow
      .connect(buyer)
      .payForMilestone("3dbbe16d-088f-4790-afb8-6216167841e6");

    await escrow
      .connect(buyer)
      .payForMilestone("30b14dd8-b676-4fba-bfc5-e2a88c7c334c");

    await escrow
      .connect(buyer)
      .payForMilestone("c90a5611-62c3-4a6b-9405-1a7ab19df2ac");

    await escrow
      .connect(admin)
      .releasePayment("3dbbe16d-088f-4790-afb8-6216167841e6");
    await escrow
      .connect(admin)
      .releasePayment("30b14dd8-b676-4fba-bfc5-e2a88c7c334c");
    await escrow
      .connect(admin)
      .releasePayment("c90a5611-62c3-4a6b-9405-1a7ab19df2ac");

    const escrowBalance = await myToken.balanceOf(escrow.target);
    const buyerBalance = await myToken.balanceOf(buyer.address);
    const sellerBalance = await myToken.balanceOf(seller.address);
    const royaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    console.log("Escrow balance =", escrowBalance);
    console.log("Buyer balance =", buyerBalance);
    console.log("Seller balance =", sellerBalance);
    console.log("Royalty balance =", royaltyBalance);

    const sellerExpectBalance =
      milestoneInfo[0][4] +
      milestoneInfo[1][4] +
      milestoneInfo[2][4] +
      milestoneInfo[3][4];

    const royaltyExpectBalance =
      Number(initRoyaltyBalance) +
      milestoneInfo[0][5] +
      milestoneInfo[1][5] +
      milestoneInfo[2][5] +
      milestoneInfo[3][5];

    expect(Number(escrowBalance)).to.eql(0);
    expect(Number(buyerBalance)).to.eql(0);
    expect(Number(sellerBalance)).to.eql(sellerExpectBalance);
    expect(Number(royaltyBalance)).to.eql(royaltyExpectBalance);

    console.log("pay for milestone secuess");
  });

  it("should check payForMilestone in recurring", async () => {
    await init(0, 4, 50, 1);

    const milestoneInfo = [
      [
        "d8afadc5-942d-4cd4-aab1-b11fd0db51e6",
        "ORDER_CONFIRMATION",
        100,
        92,
        98,
        4,
        10,
        0,
        false,
      ],
      [
        "3dbbe16d-088f-4790-afb8-6216167841e6",
        "SHIPMENT_VERIFICATION",
        200,
        204,
        196,
        8,
        0,
        0,
        false,
      ],
      [
        "30b14dd8-b676-4fba-bfc5-e2a88c7c334c",
        "CUSTOMS_CLEARANCE",
        50,
        51,
        49,
        2,
        0,
        0,
        false,
      ],
      [
        "c90a5611-62c3-4a6b-9405-1a7ab19df2ac",
        "DELIVERY_CONFIRMATION",
        150,
        153,
        147,
        6,
        0,
        0,
        false,
      ],
    ];

    await escrow.connect(admin).createMilestones(milestoneInfo);

    await myToken.connect(buyer).mintToken(550);
    await myToken
      .connect(buyer)
      .approve(escrow.target, ethers.parseEther("550"));
    const initRoyaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    await escrow
      .connect(buyer)
      .payForMilestone("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

    await expect(
      escrow
        .connect(buyer)
        .payForMilestone("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    ).to.be.revertedWith("Invalid status");

    await expect(
      escrow
        .connect(buyer)
        .makeFullPayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6")
    ).to.be.revertedWith("Only for full payment");

    await escrow
      .connect(buyer)
      .payForMilestone("3dbbe16d-088f-4790-afb8-6216167841e6");

    await escrow
      .connect(buyer)
      .payForMilestone("30b14dd8-b676-4fba-bfc5-e2a88c7c334c");

    await escrow
      .connect(buyer)
      .payForMilestone("c90a5611-62c3-4a6b-9405-1a7ab19df2ac");

    await escrow
      .connect(admin)
      .releasePayment("3dbbe16d-088f-4790-afb8-6216167841e6");
    await escrow
      .connect(admin)
      .releasePayment("30b14dd8-b676-4fba-bfc5-e2a88c7c334c");
    await escrow
      .connect(admin)
      .releasePayment("c90a5611-62c3-4a6b-9405-1a7ab19df2ac");

    const escrowBalance = await myToken.balanceOf(escrow.target);
    const buyerBalance = await myToken.balanceOf(buyer.address);
    const sellerBalance = await myToken.balanceOf(seller.address);
    const royaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    console.log("Escrow balance =", escrowBalance);
    console.log("Buyer balance =", buyerBalance);
    console.log("Seller balance =", sellerBalance);
    console.log("Royalty balance =", royaltyBalance);

    const sellerExpectBalance =
      milestoneInfo[0][4] +
      milestoneInfo[1][4] +
      milestoneInfo[2][4] +
      milestoneInfo[3][4];

    const royaltyExpectBalance =
      Number(initRoyaltyBalance) +
      milestoneInfo[0][5] +
      milestoneInfo[1][5] +
      milestoneInfo[2][5] +
      milestoneInfo[3][5];

    expect(Number(escrowBalance)).to.eql(40);
    expect(Number(buyerBalance)).to.eql(0);
    expect(Number(sellerBalance)).to.eql(sellerExpectBalance);
    expect(Number(royaltyBalance)).to.eql(royaltyExpectBalance);
    console.log("pay for milestone secuess in recurring");
  });

  // it("should check cancle order", async () => {
  //   await init(1, 4, 0, 0);

  //   const milestoneInfo = [
  //     [
  //       "d8afadc5-942d-4cd4-aab1-b11fd0db51e6",
  //       "ORDER_CONFIRMATION",
  //       100,
  //       102,
  //       98,
  //       4,
  //       0,
  //       0,
  //       false,
  //     ],
  //     [
  //       "3dbbe16d-088f-4790-afb8-6216167841e6",
  //       "SHIPMENT_VERIFICATION",
  //       200,
  //       204,
  //       196,
  //       8,
  //       0,
  //       0,
  //       false,
  //     ],
  //     [
  //       "30b14dd8-b676-4fba-bfc5-e2a88c7c334c",
  //       "CUSTOMS_CLEARANCE",
  //       50,
  //       51,
  //       49,
  //       2,
  //       0,
  //       0,
  //       false,
  //     ],
  //     [
  //       "c90a5611-62c3-4a6b-9405-1a7ab19df2ac",
  //       "DELIVERY_CONFIRMATION",
  //       150,
  //       153,
  //       147,
  //       6,
  //       0,
  //       0,
  //       false,
  //     ],
  //   ];

  //   await escrow.connect(admin).createMilestones(milestoneInfo);

  //   await myToken.connect(buyer).mintToken(510);
  //   await myToken
  //     .connect(buyer)
  //     .approve(escrow.target, ethers.parseEther("510"));

  //   const initRoyaltyBalance = await myToken.balanceOf(royaltyAddress.address);

  //   await escrow
  //     .connect(buyer)
  //     .makeFullPayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

  //   await escrow.connect(admin).cancelOrder(buyer.address, 0);

  //   await expect(
  //     escrow
  //       .connect(admin)
  //       .releasePayment("3dbbe16d-088f-4790-afb8-6216167841e6")
  //   ).to.be.revertedWith("Not funded");

  //   const escrowBalance = await myToken.balanceOf(escrow.target);
  //   const buyerBalance = await myToken.balanceOf(buyer.address);
  //   const sellerBalance = await myToken.balanceOf(seller.address);
  //   const royaltyBalance = await myToken.balanceOf(royaltyAddress.address);

  //   console.log("Escrow balance =", escrowBalance);
  //   console.log("Buyer balance =", buyerBalance);
  //   console.log("Seller balance =", sellerBalance);
  //   console.log("Royalty balance =", royaltyBalance);

  //   const sellerExpectBalance = milestoneInfo[0][4];

  //   const royaltyExpectBalance =
  //     Number(initRoyaltyBalance) + milestoneInfo[0][5];

  //   expect(Number(escrowBalance)).to.eql(0);
  //   expect(Number(buyerBalance)).to.eql(408);
  //   expect(Number(sellerBalance)).to.eql(sellerExpectBalance);
  //   expect(Number(royaltyBalance)).to.eql(royaltyExpectBalance);

  //   await init(1, 4, 0, 0);

  //   await escrow.connect(admin).createMilestones(milestoneInfo);

  //   await myToken.connect(buyer).mintToken(510);
  //   await myToken
  //     .connect(buyer)
  //     .approve(escrow.target, ethers.parseEther("510"));

  //   const initRoyaltyBalance2 = await myToken.balanceOf(royaltyAddress.address);

  //   await escrow
  //     .connect(buyer)
  //     .makeFullPayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

  //   await escrow
  //     .connect(admin)
  //     .releasePayment("3dbbe16d-088f-4790-afb8-6216167841e6");

  //   await escrow.connect(admin).cancelOrder(buyer.address, 0);

  //   const escrowBalance2 = await myToken.balanceOf(escrow.target);
  //   const buyerBalance2 = await myToken.balanceOf(buyer.address);
  //   const sellerBalance2 = await myToken.balanceOf(seller.address);
  //   const royaltyBalance2 = await myToken.balanceOf(royaltyAddress.address);

  //   console.log("Escrow balance =", escrowBalance2);
  //   console.log("Buyer balance =", buyerBalance2);
  //   console.log("Seller balance =", sellerBalance2);
  //   console.log("Royalty balance =", royaltyBalance2);

  //   const sellerExpectBalance2 = milestoneInfo[0][4] + milestoneInfo[1][4];

  //   const royaltyExpectBalance2 =
  //     Number(initRoyaltyBalance2) + milestoneInfo[0][5] + milestoneInfo[1][5];

  //   expect(Number(escrowBalance2)).to.eql(0);
  //   expect(Number(buyerBalance2)).to.eql(204);
  //   expect(Number(sellerBalance2)).to.eql(sellerExpectBalance2);
  //   expect(Number(royaltyBalance2)).to.eql(royaltyExpectBalance2);

  //   await init(0, 4, 0, 0);

  //   await escrow.connect(admin).createMilestones(milestoneInfo);

  //   await myToken.connect(buyer).mintToken(510);
  //   await myToken
  //     .connect(buyer)
  //     .approve(escrow.target, ethers.parseEther("510"));

  //   const initRoyaltyBalance3 = await myToken.balanceOf(royaltyAddress.address);

  //   await escrow
  //     .connect(buyer)
  //     .payForMilestone("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

  //   await escrow
  //     .connect(buyer)
  //     .payForMilestone("3dbbe16d-088f-4790-afb8-6216167841e6");

  //   await escrow.connect(admin).cancelOrder(buyer.address, 0);

  //   await escrow
  //     .connect(buyer)
  //     .payForMilestone("30b14dd8-b676-4fba-bfc5-e2a88c7c334c"); //

  //   const escrowBalance3 = await myToken.balanceOf(escrow.target);
  //   const buyerBalance3 = await myToken.balanceOf(buyer.address);
  //   const sellerBalance3 = await myToken.balanceOf(seller.address);
  //   const royaltyBalance3 = await myToken.balanceOf(royaltyAddress.address);

  //   console.log("Escrow balance =", escrowBalance3);
  //   console.log("Buyer balance =", buyerBalance3);
  //   console.log("Seller balance =", sellerBalance3);
  //   console.log("Royalty balance =", royaltyBalance3);

  //   const sellerExpectBalance3 = milestoneInfo[0][4] + milestoneInfo[1][4];

  //   const royaltyExpectBalance3 =
  //     Number(initRoyaltyBalance3) + milestoneInfo[0][5] + milestoneInfo[1][5];

  //   // expect(Number(escrowBalance3)).to.eql(0);
  //   // expect(Number(buyerBalance3)).to.eql(204);
  //   // expect(Number(sellerBalance3)).to.eql(sellerExpectBalance3);
  //   // expect(Number(royaltyBalance3)).to.eql(royaltyExpectBalance3);

  //   await init(0, 4, 0, 0);

  //   await escrow.connect(admin).createMilestones(milestoneInfo);

  //   await myToken.connect(buyer).mintToken(510);
  //   await myToken
  //     .connect(buyer)
  //     .approve(escrow.target, ethers.parseEther("510"));

  //   const initRoyaltyBalance4 = await myToken.balanceOf(royaltyAddress.address);

  //   await escrow
  //     .connect(buyer)
  //     .payForMilestone("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

  //   await escrow
  //     .connect(buyer)
  //     .payForMilestone("3dbbe16d-088f-4790-afb8-6216167841e6");

  //   await escrow
  //     .connect(buyer)
  //     .payForMilestone("30b14dd8-b676-4fba-bfc5-e2a88c7c334c"); //

  //   await escrow.connect(admin).cancelOrder(buyer.address, 0);

  //   // await escrow
  //   //   .connect(admin)
  //   //   .releasePayment("30b14dd8-b676-4fba-bfc5-e2a88c7c334c"); //

  //   const escrowBalance4 = await myToken.balanceOf(escrow.target);
  //   const buyerBalance4 = await myToken.balanceOf(buyer.address);
  //   const sellerBalance4 = await myToken.balanceOf(seller.address);
  //   const royaltyBalance4 = await myToken.balanceOf(royaltyAddress.address);

  //   console.log("Escrow balance =", escrowBalance4);
  //   console.log("Buyer balance =", buyerBalance4);
  //   console.log("Seller balance =", sellerBalance4);
  //   console.log("Royalty balance =", royaltyBalance4);

  //   const sellerExpectBalance4 = milestoneInfo[0][4] + milestoneInfo[1][4];

  //   const royaltyExpectBalance4 =
  //     Number(initRoyaltyBalance4) + milestoneInfo[0][5] + milestoneInfo[1][5];

  //   // expect(Number(escrowBalance4)).to.eql(0);
  //   // expect(Number(buyerBalance4)).to.eql(204);
  //   // expect(Number(sellerBalance4)).to.eql(sellerExpectBalance4);
  //   // expect(Number(royaltyBalance4)).to.eql(royaltyExpectBalance4)
  //   // ;
  // });

  it("should check adjust milestone", async () => {
    await init(1, 4, 0, 0);

    const milestoneInfo = [
      [
        "d8afadc5-942d-4cd4-aab1-b11fd0db51e6",
        "ORDER_CONFIRMATION",
        100,
        102,
        98,
        4,
        0,
        0,
        false,
      ],
      [
        "3dbbe16d-088f-4790-afb8-6216167841e6",
        "SHIPMENT_VERIFICATION",
        200,
        204,
        196,
        8,
        0,
        0,
        false,
      ],
      [
        "30b14dd8-b676-4fba-bfc5-e2a88c7c334c",
        "CUSTOMS_CLEARANCE",
        50,
        51,
        49,
        2,
        0,
        0,
        false,
      ],
      [
        "c90a5611-62c3-4a6b-9405-1a7ab19df2ac",
        "DELIVERY_CONFIRMATION",
        150,
        153,
        147,
        6,
        0,
        0,
        false,
      ],
    ];

    await escrow.connect(admin).createMilestones(milestoneInfo);

    await myToken.connect(buyer).mintToken(510);
    await myToken
      .connect(buyer)
      .approve(escrow.target, ethers.parseEther("510"));

    const initRoyaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    await escrow
      .connect(buyer)
      .makeFullPayment("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

    await escrow
      .connect(admin)
      .releasePayment("3dbbe16d-088f-4790-afb8-6216167841e6");

    await escrow
      .connect(admin)
      .releasePayment("30b14dd8-b676-4fba-bfc5-e2a88c7c334c");

    await escrow
      .connect(admin)
      .adjustLastMilestone("c90a5611-62c3-4a6b-9405-1a7ab19df2ac", 150);

    await escrow
      .connect(admin)
      .releasePayment("c90a5611-62c3-4a6b-9405-1a7ab19df2ac");

    const escrowBalance = await myToken.balanceOf(escrow.target);
    const buyerBalance = await myToken.balanceOf(buyer.address);
    const sellerBalance = await myToken.balanceOf(seller.address);
    const royaltyBalance = await myToken.balanceOf(royaltyAddress.address);

    console.log("Escrow balance =", escrowBalance);
    console.log("Buyer balance =", buyerBalance);
    console.log("Seller balance =", sellerBalance);
    console.log("Royalty balance =", royaltyBalance);

    const sellerExpectBalance =
      milestoneInfo[0][4] +
      milestoneInfo[1][4] +
      milestoneInfo[2][4] +
      milestoneInfo[3][4] -
      2;

    const royaltyExpectBalance =
      Number(initRoyaltyBalance) +
      milestoneInfo[0][5] +
      milestoneInfo[1][5] +
      milestoneInfo[2][5] +
      milestoneInfo[3][5] -
      1;

    expect(Number(escrowBalance)).to.eql(0);
    expect(Number(buyerBalance)).to.eql(3);
    expect(Number(sellerBalance)).to.eql(sellerExpectBalance);
    expect(Number(royaltyBalance)).to.eql(royaltyExpectBalance);

    await init(0, 4, 0, 0);

    await escrow.connect(admin).createMilestones(milestoneInfo);

    await myToken.connect(buyer).mintToken(510);
    await myToken
      .connect(buyer)
      .approve(escrow.target, ethers.parseEther("510"));

    const initRoyaltyBalance2 = await myToken.balanceOf(royaltyAddress.address);

    await escrow
      .connect(buyer)
      .payForMilestone("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

    await escrow
      .connect(buyer)
      .payForMilestone("3dbbe16d-088f-4790-afb8-6216167841e6");

    await escrow
      .connect(admin)
      .releasePayment("3dbbe16d-088f-4790-afb8-6216167841e6");

    await escrow
      .connect(buyer)
      .payForMilestone("30b14dd8-b676-4fba-bfc5-e2a88c7c334c");

    await escrow
      .connect(admin)
      .releasePayment("30b14dd8-b676-4fba-bfc5-e2a88c7c334c");

    await escrow
      .connect(buyer)
      .payForMilestone("c90a5611-62c3-4a6b-9405-1a7ab19df2ac");

    await escrow
      .connect(admin)
      .adjustLastMilestone("c90a5611-62c3-4a6b-9405-1a7ab19df2ac", 150);

    await escrow
      .connect(admin)
      .releasePayment("c90a5611-62c3-4a6b-9405-1a7ab19df2ac");

    const escrowBalance2 = await myToken.balanceOf(escrow.target);
    const buyerBalance2 = await myToken.balanceOf(buyer.address);
    const sellerBalance2 = await myToken.balanceOf(seller.address);
    const royaltyBalance2 = await myToken.balanceOf(royaltyAddress.address);

    console.log("Escrow balance =", escrowBalance2);
    console.log("Buyer balance =", buyerBalance2);
    console.log("Seller balance =", sellerBalance2);
    console.log("Royalty balance =", royaltyBalance2);

    const sellerExpectBalance2 =
      milestoneInfo[0][4] +
      milestoneInfo[1][4] +
      milestoneInfo[2][4] +
      milestoneInfo[3][4] -
      2;

    const royaltyExpectBalance2 =
      Number(initRoyaltyBalance) +
      milestoneInfo[0][5] +
      milestoneInfo[1][5] +
      milestoneInfo[2][5] +
      milestoneInfo[3][5] -
      1;

    expect(Number(escrowBalance2)).to.eql(0);
    expect(Number(buyerBalance2)).to.eql(3);
    expect(Number(sellerBalance2)).to.eql(sellerExpectBalance2);
    expect(Number(royaltyBalance2)).to.eql(royaltyExpectBalance2);
  });

  it("should cancle order2" , async () => {
     await init(1, 4, 0, 0);

    await escrow.connect(admin).cancelOrder(buyer.address, 0);
  })
});
