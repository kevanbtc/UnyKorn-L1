/**
 * Unykorn MCP Validation Server
 * 
 * Autonomous smart contract validation, gas optimization, and security scanning
 * using the Model Context Protocol (MCP).
 * 
 * Features:
 * - Real-time contract validation against best practices
 * - Automated gas optimization analysis
 * - Security vulnerability scanning
 * - Integration with VS Code and AI assistants
 * - Continuous monitoring of deployed contracts
 */

const { Server } = require("@modelcontextprotocol/sdk/server/index.js");
const { StdioServerTransport } = require("@modelcontextprotocol/sdk/server/stdio.js");
const {
  CallToolRequestSchema,
  ListToolsRequestSchema,
} = require("@modelcontextprotocol/sdk/types.js");
const fs = require("fs");
const path = require("path");
const ethers = require("ethers");
require("dotenv").config({ path: path.join(__dirname, "../.env") });

// Import tools
const { validateContract } = require("./tools/validate-contract");
const { optimizeGas } = require("./tools/gas-optimizer");
const { scanSecurity } = require("./tools/security-scanner");
const { analyzeCompliance } = require("./tools/compliance-analyzer");
const { logger } = require("./utils/logger");

// Server configuration
const server = new Server(
  {
    name: "unykorn-mcp-server",
    version: "1.0.0",
  },
  {
    capabilities: {
      tools: {},
    },
  }
);

// Define available tools
const TOOLS = [
  {
    name: "validate_contract",
    description: "Validate Solidity contract against best practices and standards",
    inputSchema: {
      type: "object",
      properties: {
        contractPath: {
          type: "string",
          description: "Path to the Solidity contract file",
        },
        contractName: {
          type: "string",
          description: "Name of the contract to validate",
        },
        checks: {
          type: "array",
          items: { type: "string" },
          description: "Specific checks to run (optional). Options: reentrancy, access-control, overflow, gas, events",
        },
      },
      required: ["contractPath", "contractName"],
    },
  },
  {
    name: "optimize_gas",
    description: "Analyze contract for gas optimization opportunities",
    inputSchema: {
      type: "object",
      properties: {
        contractPath: {
          type: "string",
          description: "Path to the Solidity contract file",
        },
        contractName: {
          type: "string",
          description: "Name of the contract",
        },
        threshold: {
          type: "number",
          description: "Minimum gas savings threshold to report (default: 1000)",
        },
      },
      required: ["contractPath", "contractName"],
    },
  },
  {
    name: "scan_security",
    description: "Perform comprehensive security vulnerability scan",
    inputSchema: {
      type: "object",
      properties: {
        contractPath: {
          type: "string",
          description: "Path to the Solidity contract file",
        },
        severity: {
          type: "string",
          enum: ["all", "critical", "high", "medium"],
          description: "Minimum severity level to report (default: all)",
        },
      },
      required: ["contractPath"],
    },
  },
  {
    name: "analyze_compliance",
    description: "Analyze contract for regulatory compliance (KYC/AML integration)",
    inputSchema: {
      type: "object",
      properties: {
        contractPath: {
          type: "string",
          description: "Path to the Solidity contract file",
        },
        jurisdiction: {
          type: "string",
          description: "Target jurisdiction (e.g., US, EU, GLOBAL)",
        },
      },
      required: ["contractPath"],
    },
  },
  {
    name: "batch_validate",
    description: "Validate multiple contracts in batch",
    inputSchema: {
      type: "object",
      properties: {
        contractsDir: {
          type: "string",
          description: "Directory containing contracts to validate",
        },
        pattern: {
          type: "string",
          description: "Glob pattern for contract files (default: *.sol)",
        },
      },
      required: ["contractsDir"],
    },
  },
  {
    name: "generate_report",
    description: "Generate comprehensive validation report for all contracts",
    inputSchema: {
      type: "object",
      properties: {
        projectRoot: {
          type: "string",
          description: "Root directory of the project",
        },
        format: {
          type: "string",
          enum: ["json", "markdown", "html"],
          description: "Output format (default: markdown)",
        },
      },
      required: ["projectRoot"],
    },
  },
];

// Handle tool listing
server.setRequestHandler(ListToolsRequestSchema, async () => {
  logger.info("Listing available tools");
  return {
    tools: TOOLS,
  };
});

// Handle tool execution
server.setRequestHandler(CallToolRequestSchema, async (request) => {
  const { name, arguments: args } = request.params;
  
  logger.info(`Executing tool: ${name}`, { args });
  
  try {
    switch (name) {
      case "validate_contract": {
        const result = await validateContract(
          args.contractPath,
          args.contractName,
          args.checks
        );
        return {
          content: [
            {
              type: "text",
              text: JSON.stringify(result, null, 2),
            },
          ],
        };
      }
      
      case "optimize_gas": {
        const result = await optimizeGas(
          args.contractPath,
          args.contractName,
          args.threshold || 1000
        );
        return {
          content: [
            {
              type: "text",
              text: JSON.stringify(result, null, 2),
            },
          ],
        };
      }
      
      case "scan_security": {
        const result = await scanSecurity(
          args.contractPath,
          args.severity || "all"
        );
        return {
          content: [
            {
              type: "text",
              text: JSON.stringify(result, null, 2),
            },
          ],
        };
      }
      
      case "analyze_compliance": {
        const result = await analyzeCompliance(
          args.contractPath,
          args.jurisdiction || "GLOBAL"
        );
        return {
          content: [
            {
              type: "text",
              text: JSON.stringify(result, null, 2),
            },
          ],
        };
      }
      
      case "batch_validate": {
        const contractsDir = args.contractsDir;
        const pattern = args.pattern || "*.sol";
        const glob = require("glob");
        
        const files = glob.sync(path.join(contractsDir, pattern));
        const results = [];
        
        for (const file of files) {
          const contractName = path.basename(file, ".sol");
          try {
            const result = await validateContract(file, contractName);
            results.push({ file, contractName, result });
          } catch (error) {
            results.push({ file, contractName, error: error.message });
          }
        }
        
        return {
          content: [
            {
              type: "text",
              text: JSON.stringify(results, null, 2),
            },
          ],
        };
      }
      
      case "generate_report": {
        const { generateFullReport } = require("./tools/report-generator");
        const result = await generateFullReport(
          args.projectRoot,
          args.format || "markdown"
        );
        return {
          content: [
            {
              type: "text",
              text: JSON.stringify(result, null, 2),
            },
          ],
        };
      }
      
      default:
        throw new Error(`Unknown tool: ${name}`);
    }
  } catch (error) {
    logger.error(`Tool execution failed: ${name}`, { error: error.message });
    return {
      content: [
        {
          type: "text",
          text: `Error: ${error.message}`,
        },
      ],
      isError: true,
    };
  }
});

// Start server
async function main() {
  logger.info("Starting Unykorn MCP Validation Server");
  
  const transport = new StdioServerTransport();
  await server.connect(transport);
  
  logger.info("Server running on stdio transport");
  logger.info("Available tools:", TOOLS.map(t => t.name).join(", "));
}

// Error handling
process.on("unhandledRejection", (reason, promise) => {
  logger.error("Unhandled Rejection at:", promise, "reason:", reason);
});

process.on("uncaughtException", (error) => {
  logger.error("Uncaught Exception:", error);
  process.exit(1);
});

// Graceful shutdown
process.on("SIGINT", () => {
  logger.info("Shutting down gracefully...");
  process.exit(0);
});

// Run server
main().catch((error) => {
  logger.error("Fatal error:", error);
  process.exit(1);
});
