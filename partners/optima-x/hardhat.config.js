require("@nomicfoundation/hardhat-toolbox");
require("@nomicfoundation/hardhat-verify");
require("dotenv").config();

/** @type import('hardhat/config').HardhatUserConfig */
module.exports = {
  solidity: {
    version: "0.8.20",
    settings: {
      optimizer: {
        enabled: true,
        runs: 200,
      },
      viaIR: true, // Enable via-IR for better optimization
    },
  },
  
  networks: {
    // Local development network
    hardhat: {
      chainId: 1337,
      accounts: {
        count: 10,
        accountsBalance: "10000000000000000000000", // 10,000 ETH per account
      },
    },
    
    // Unykorn L1 Mainnet (ChainID 1337)
    unykorn: {
      url: process.env.UNYKORN_RPC_URL || "http://3.226.97.70:8545",
      chainId: 1337,
      accounts: process.env.DEPLOYER_PRIVATE_KEY ? [process.env.DEPLOYER_PRIVATE_KEY] : [],
      gasPrice: "auto",
      gas: "auto",
      timeout: 60000,
    },
    
    // Unykorn L1 Testnet (if different from mainnet)
    unykornTestnet: {
      url: process.env.UNYKORN_TESTNET_RPC_URL || "http://3.226.97.70:8545",
      chainId: 1337,
      accounts: process.env.DEPLOYER_PRIVATE_KEY ? [process.env.DEPLOYER_PRIVATE_KEY] : [],
      gasPrice: "auto",
      gas: "auto",
      timeout: 60000,
    },
  },
  
  // Etherscan/Explorer configuration for Unykorn L1
  etherscan: {
    apiKey: {
      unykorn: process.env.UNYKORN_EXPLORER_API_KEY || "placeholder",
    },
    customChains: [
      {
        network: "unykorn",
        chainId: 1337,
        urls: {
          apiURL: "https://scan.unykorn.org/api",
          browserURL: "https://scan.unykorn.org",
        },
      },
    ],
  },
  
  // Gas reporter configuration
  gasReporter: {
    enabled: process.env.REPORT_GAS === "true",
    currency: "USD",
    coinmarketcap: process.env.COINMARKETCAP_API_KEY,
    outputFile: "gas-report.txt",
    noColors: true,
  },
  
  // Paths configuration
  paths: {
    sources: "./contracts",
    tests: "./test",
    cache: "./cache",
    artifacts: "./artifacts",
  },
  
  // Mocha test configuration
  mocha: {
    timeout: 60000, // 60 seconds
  },
};
