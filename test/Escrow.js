const {
  time,
  loadFixture,
} = require("@nomicfoundation/hardhat-toolbox/network-helpers");
const { anyValue } = require("@nomicfoundation/hardhat-chai-matchers/withArgs");
const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("Escrow", function () {

  let escrow;
  let factoryContrect;

  beforeEach(async () => {
    const Escrow = await ethers.getContractFactory("Escrow");
    escrow = await Escrow.deploy(ethers.ZeroAddress , ethers.ZeroAddress , ethers.ZeroAddress , ethers.ZeroAddress , ethers.ZeroAddress);
    await escrow.waitForDeployment();

    const FactoryContrect = await ethers.getContractFactory("FactoryContrect");
    factoryContrect = await FactoryContrect.deploy(escrow.target);

    await factoryContrect.waitForDeployment();

    console.log(escrow.target);
    console.log(factoryContrect.target);
  })

  it("shold tarnsfer Token" , async () => {
    const [owner , user1] = await ethers.getSigners();

    const address = await factoryContrect.createContrect();    

    console.log(address)

  })

});
