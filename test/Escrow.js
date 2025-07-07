const {
  time,
  loadFixture,
} = require("@nomicfoundation/hardhat-toolbox/network-helpers");
const { anyValue } = require("@nomicfoundation/hardhat-chai-matchers/withArgs");
const { expect } = require("chai");
const { ethers, upgrades } = require("hardhat");
const { Client, PrivateKey, AccountAllowanceApproveTransaction } = require("@hashgraph/sdk");
const axios = require('axios');

describe("Escrow", function () {
  let escrow;
  let factoryContrect;
  let myAc;
  let myToken
  let owner , admin , buyer , seller;

  beforeEach(async () => {

    const MyToken = await ethers.getContractFactory("MyToken");
    myToken = await MyToken.deploy();

    await myToken.waitForDeployment();

    console.log(myToken.target);

    [owner] = await ethers.getSigners();
    [admin] = await ethers.getSigners();
    [buyer] = await ethers.getSigners();
    [seller] = await ethers.getSigners();

      const Escrow = await ethers.getContractFactory("Escrow");
    escrow = await upgrades.deployProxy(
      Escrow,
      [
        myToken.target,
        myToken.target,
        admin.address,
        buyer.address,
        seller.address,
        100,
        0
      ],
      { initializer: "initialize" }
    );
    await escrow.waitForDeployment();

    const FactoryContrect = await ethers.getContractFactory("FactoryContrect");
    factoryContrect = await FactoryContrect.deploy(escrow.target);

    await factoryContrect.waitForDeployment();

    console.log(escrow.target);
    console.log(factoryContrect.target);


  }, 10000);

  it("shold tarnsfer Token", async () => {
    await myToken.connect(buyer).mintToken(ethers.parseEther("100"));
    await myToken.connect(buyer).approve(escrow.target , 100);
    await escrow.connect(buyer).escrowFullPay(myToken.target);

    console.log(await myToken.balanceOf(escrow.target));
  }, 10000);
});
