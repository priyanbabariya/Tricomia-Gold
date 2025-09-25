require("@nomicfoundation/hardhat-toolbox");
require("dotenv").config();
require("@openzeppelin/hardhat-upgrades");

/** @type import('hardhat/config').HardhatUserConfig */
module.exports = {
  solidity: {
    version: "0.8.28", // Make sure it's >= 0.8.13
    settings: {
      viaIR: true,
      optimizer: {
        enabled: true,
        runs: 200,
      },
      metadata: {
        // Ensure the metadata hash is included (necessary for full metadata JSON)
        bytecodeHash: "ipfs",
      },
      outputSelection: {
        "*": {
          "*": ["abi", "evm.bytecode", "evm.deployedBytecode", "metadata"],
        },
      },
    },
  },

  networks: {
    hedera: {
      url: "https://testnet.hashio.io/api",
      chainId: 296,
      accounts: [process.env.HEDERA_ACCOUNT_PRIVATE_KEY],
    },
  },
};
