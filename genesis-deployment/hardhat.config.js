require("@nomicfoundation/hardhat-toolbox");
require("dotenv").config();

/** @type import('hardhat/config').HardhatUserConfig */
module.exports = {
  solidity: {
    version: "0.8.20",
    settings: {
      optimizer: {
        enabled: true,
        runs: 200
      }
    }
  },
  networks: {
    unykorn: {
      url: "http://3.226.97.70:8545",
      accounts: process.env.GENESIS_PRIVATE_KEY ? [process.env.GENESIS_PRIVATE_KEY] : [],
      chainId: 1337,
      timeout: 60000
    },
    localhost: {
      url: "http://localhost:8545",
      accounts: process.env.GENESIS_PRIVATE_KEY ? [process.env.GENESIS_PRIVATE_KEY] : [],
      chainId: 1337
    }
  },
  paths: {
    sources: "./contracts",
    tests: "./test",
    cache: "./cache",
    artifacts: "./artifacts"
  }
};
