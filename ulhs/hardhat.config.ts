import { HardhatUserConfig } from "hardhat/config";
import "@nomicfoundation/hardhat-toolbox";
import "@openzeppelin/hardhat-upgrades";
import "@typechain/hardhat";
import "hardhat-deploy";
import "hardhat-gas-reporter";
import "solidity-coverage";
import * as dotenv from "dotenv";

// Import all task modules
import "./tasks/hub";
import "./tasks/spoke";
import "./tasks/user";
import "./tasks/xrpl";
import "./tasks/aave";
import "./tasks/pof";
import "./tasks/governance";
import "./tasks/compliance";

dotenv.config();

const config: HardhatUserConfig = {
  solidity: {
    version: "0.8.22",
    settings: {
      optimizer: {
        enabled: true,
        runs: 200,
      },
      viaIR: false,
    },
  },

  networks: {
    // Unykorn Layer 1 (local)
    unykorn_local: {
      url: "http://127.0.0.1:8545",
      chainId: 1337,
      accounts: process.env.PRIVATE_KEY ? [process.env.PRIVATE_KEY] : [],
    },

    // Unykorn Layer 1 (mainnet)
    unykorn: {
      url: process.env.UNYKORN_RPC || "https://rpc.unykorn.org",
      chainId: 1337,
      accounts: process.env.PRIVATE_KEY ? [process.env.PRIVATE_KEY] : [],
      gasPrice: 1000000000, // 1 gwei
    },

    // Ethereum mainnet (for Aave integration testing)
    mainnet: {
      url: process.env.ETHEREUM_RPC || "",
      chainId: 1,
      accounts: process.env.PRIVATE_KEY ? [process.env.PRIVATE_KEY] : [],
    },

    // Polygon (for Aave v3 integration)
    polygon: {
      url: process.env.POLYGON_RPC || "https://polygon-rpc.com",
      chainId: 137,
      accounts: process.env.PRIVATE_KEY ? [process.env.PRIVATE_KEY] : [],
    },

    // Hardhat network for testing
    hardhat: {
      chainId: 1337,
      forking: process.env.FORK_ETHEREUM === "true"
        ? {
            url: process.env.ETHEREUM_RPC || "",
            blockNumber: parseInt(process.env.FORK_BLOCK || "0"),
          }
        : undefined,
    },
  },

  // Etherscan verification (for Unykorn L1 block explorer)
  etherscan: {
    apiKey: {
      unykorn: process.env.UNYKORN_SCAN_API_KEY || "dummy",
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

  // TypeChain configuration
  typechain: {
    outDir: "typechain-types",
    target: "ethers-v6",
  },

  // Hardhat deploy configuration
  namedAccounts: {
    deployer: {
      default: 0,
      unykorn: 0,
      unykorn_local: 0,
    },
    admin: {
      default: 0,
      unykorn: process.env.ADMIN_ADDRESS || 0,
    },
    operator: {
      default: 1,
      unykorn: process.env.OPERATOR_ADDRESS || 1,
    },
  },

  paths: {
    sources: "./contracts",
    tests: "./test",
    cache: "./cache",
    artifacts: "./artifacts",
    deploy: "./deploy",
    deployments: "./deployments",
  },

  mocha: {
    timeout: 200000, // 200 seconds for blockchain tests
  },
};

export default config;
