require("@nomicfoundation/hardhat-toolbox");
require("dotenv").config();

/** @type import('hardhat/config').HardhatUserConfig */
module.exports = {
  solidity: "0.8.28",

  networks:{ 
    hedera: {
      url: "https://testnet.hashio.io/api",
      chainId: 296,
      accounts: [process.env.ACCOUNT_PRIVATE_KEY]
    }
  }
};
