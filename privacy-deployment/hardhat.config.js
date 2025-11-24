require("@nomicfoundation/hardhat-toolbox");
require("dotenv").config();

/**
 * Hardhat configuration for Unykorn Privacy System deployment
 * 
 * SECURITY NOTICE:
 * - NEVER commit .env file with private keys
 * - Use hardware wallet for production deployments
 * - Rotate keys after initial deployment
 */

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
    // Unykorn L1 Mainnet
    unykorn: {
      url: process.env.RPC_URL || "http://3.226.97.70:8545",
      chainId: 1337,
      // DO NOT USE PRIVATE KEY DIRECTLY IN PRODUCTION
      // This is for initial setup only - migrate to hardware wallet
      accounts: process.env.PRIVACY_ADMIN_KEY ? [process.env.PRIVACY_ADMIN_KEY] : [],
      gasPrice: 1000000000, // 1 gwei
      gas: 8000000
    },
    // Local development
    localhost: {
      url: "http://127.0.0.1:8545",
      chainId: 1337,
      accounts: process.env.PRIVACY_ADMIN_KEY ? [process.env.PRIVACY_ADMIN_KEY] : []
    }
  },
  paths: {
    sources: "../contracts/privacy",
    tests: "./test",
    cache: "./cache",
    artifacts: "./artifacts"
  },
  mocha: {
    timeout: 40000
  }
};
