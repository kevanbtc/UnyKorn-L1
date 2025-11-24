require("@nomicfoundation/hardhat-toolbox");
require("@openzeppelin/hardhat-upgrades");
require("dotenv").config();

/** @type import('hardhat/config').HardhatUserConfig */
module.exports = {
  solidity: {
    compilers: [
      {
        version: "0.8.20",
        settings: {
          optimizer: {
            enabled: true,
            runs: 200,
          },
          viaIR: false,
        },
      },
      {
        version: "0.8.22",
        settings: {
          optimizer: {
            enabled: true,
            runs: 200,
          },
          viaIR: false,
        },
      },
    ],
  },
  networks: {
    // Local Hardhat network
    hardhat: {
      chainId: 31337,
      accounts: {
        count: 20,
        accountsBalance: "10000000000000000000000", // 10000 ETH
      },
    },
    // Unykorn L1 Mainnet (Chain ID 1337)
    unykorn: {
      url: process.env.UNYKORN_RPC_URL || "https://rpc.unykorn.org",
      chainId: 1337,
      accounts: process.env.PRIVATE_KEY ? [process.env.PRIVATE_KEY] : [],
      gasPrice: "auto",
      gas: "auto",
      timeout: 120000, // 2 minutes
    },
    // Unykorn L1 Testnet (if exists)
    unykornTestnet: {
      url: process.env.UNYKORN_TESTNET_RPC_URL || "https://testnet-rpc.unykorn.org",
      chainId: 13370, // Example testnet chain ID
      accounts: process.env.PRIVATE_KEY ? [process.env.PRIVATE_KEY] : [],
      gasPrice: "auto",
      gas: "auto",
    },
  },
  paths: {
    sources: "./contracts",
    tests: "./test",
    cache: "./cache",
    artifacts: "./artifacts",
  },
  gasReporter: {
    enabled: process.env.REPORT_GAS === "true",
    currency: "USD",
    coinmarketcap: process.env.COINMARKETCAP_API_KEY || undefined,
    outputFile: "gas-report.txt",
    noColors: false,
    excludeContracts: [],
  },
  etherscan: {
    apiKey: {
      unykorn: process.env.UNYKORN_EXPLORER_API_KEY || "not_required",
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
  mocha: {
    timeout: 60000, // 60 seconds for tests
  },
};
