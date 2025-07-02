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

  beforeEach(async () => {
    const Escrow = await ethers.getContractFactory("Escrow");
    escrow = await upgrades.deployProxy(
      Escrow,
      [
        ethers.ZeroAddress,
        "0x00000000000000000000000000000000005fa4b5",
        ethers.ZeroAddress,
        "0xBFa14fbcF947fdD830067EEF7Ab18C00c4B6E230",
        ethers.ZeroAddress,
      ],
      { initializer: "initialize" }
    );
    await escrow.waitForDeployment();

    const FactoryContrect = await ethers.getContractFactory("FactoryContrect");
    factoryContrect = await FactoryContrect.deploy(escrow.target);

    await factoryContrect.waitForDeployment();

    console.log(escrow.target);
    console.log(factoryContrect.target);

    myAc = new ethers.Wallet(process.env.ACCOUNT_PRIVATE_KEY , ethers.provider);

    console.log(myAc)
  }, 10000);

  it("shold tarnsfer Token", async () => {
    const [owner, user1] = await ethers.getSigners();

    const operatorId = process.env.OPERATOR_ID;
    const operatorKey = PrivateKey.fromStringDer(process.env.OPERATOR_KEY);
    const network = process.env.HEDERA_NETWORK;
    const client = Client.forName(network).setOperator(operatorId, operatorKey);

    const response = await axios.get(
      "https://testnet.mirrornode.hedera.com/api/v1/contracts/"+escrow.target
    );

    console.log(response);

    const tx = await new AccountAllowanceApproveTransaction()
      .approveTokenAllowance(
        "0.0.6268085", // USDC token ID
        "0.0.6255960", // the user's Hedera account ID
        response.data.contract_id, // your smart contract's account ID
        ethers.parseEther("1") // amount of USDC to allow
      )
      .freezeWith(client)
      .sign(PrivateKey.fromStringECDSA(process.env.ACCOUNT_PRIVATE_KEY));

    const submitTx = await tx.execute(client);
    const receipt = await submitTx.getReceipt(client);

    console.log("Approval status:", receipt.status.toString());

    try{
      await escrow.connect(myAc).sendMoney(ethers.parseEther("1"));
    } catch(err){
      console.log(err)
    }
  }, 10000);
});
