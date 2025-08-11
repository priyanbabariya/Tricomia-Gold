const {
  time,
  loadFixture,
} = require("@nomicfoundation/hardhat-toolbox/network-helpers");
const { anyValue } = require("@nomicfoundation/hardhat-chai-matchers/withArgs");
const { expect } = require("chai");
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

  beforeEach(async () => {
    const MyToken = await ethers.getContractFactory("MyToken");
    myToken = await MyToken.deploy();

    await myToken.waitForDeployment();

    // console.log(myToken.target);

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
        0,
        4,
        0,
        0,
        "hello_world",
      ],
      { initializer: "initialize" }
    );
    await escrow.waitForDeployment();

    // const FactoryContrect = await ethers.getContractFactory("FactoryContrect");
    // factoryContrect = await FactoryContrect.deploy(escrow.target);

    // await factoryContrect.waitForDeployment();

    // const Bytes = await ethers.getContractFactory("Bytes");
    // bytes = await Bytes.deploy();

    // await bytes.waitForDeployment();

    console.log(escrow.target);
    // console.log(factoryContrect.target);
  }, 10000);

  it("should initmilestone", async () => {
    // await myToken.connect(buyer).mintToken(ethers.parseEther("100"));
    // await myToken.connect(buyer).approve(escrow.target , 100);
    // await escrow.connect(buyer).escrowFullPay(myToken.target);

    // const bytesData = await bytes.encodeInitializeDataEn("0x00000000000000000000000000000000006129Aa" , "0xE3BE13F183c59766C48d63963C9D169C12016821" , "0xE3BE13F183c59766C48d63963C9D169C12016821" , "0xE3BE13F183c59766C48d63963C9D169C12016821"  , "0xE3BE13F183c59766C48d63963C9D169C12016821" , "0xE3BE13F183c59766C48d63963C9D169C12016821" , 1, 4 , 0, 12 );

    // console.log(bytesData);
    // console.log(await myToken.balanceOf(escrow.target));

    console.log("admin address ", admin.address);
    console.log("buyer address ", buyer.address);

    await escrow.connect(admin).createMilestones([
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
    ]);

    console.log(escrow.target, "escrow address");
    await myToken.connect(buyer).mintToken(500);
    await myToken
      .connect(buyer)
      .approve(escrow.target, ethers.parseEther("500"));

    await escrow
      .connect(buyer)
      .payForMilestone("d8afadc5-942d-4cd4-aab1-b11fd0db51e6");

    console.log("escrow balance = ", await myToken.balanceOf(escrow.target));
    console.log("buyer balance = ", await myToken.balanceOf(buyer.address));
    console.log("s balance = ", await myToken.balanceOf(seller.address));
    console.log(
      "r balance = ",
      await myToken.balanceOf(royaltyAddress.address)
    );

    await escrow
      .connect(buyer)
      .payForMilestone("3dbbe16d-088f-4790-afb8-6216167841e6");

    await escrow.connect(admin).cancelOrder(buyer.address, 500);
  }, 10000);
});

// 0x5FC8d32690cc91D4c39d9d3abcBD16989F875707
