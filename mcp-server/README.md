# Unykorn MCP Validation Server

Autonomous smart contract validation, gas optimization, and security scanning server using the Model Context Protocol (MCP).

## Features

- **Contract Validation**: Validate Solidity contracts against best practices
- **Gas Optimization**: Analyze contracts for gas optimization opportunities
- **Security Scanning**: Comprehensive vulnerability detection
- **Compliance Analysis**: Regulatory compliance checks (KYC/AML, GDPR, MiCA)
- **VS Code Integration**: Seamless integration with AI assistants

## Installation

```bash
cd mcp-server
npm install
```

## Usage

### Start MCP Server

```bash
npm start
```

### Run Tools Directly

```bash
# Validate a contract
node tools/validate-contract.js ../contracts/SystemConfig.sol SystemConfig

# Optimize gas
node tools/gas-optimizer.js ../contracts/CollateralManager.sol CollateralManager

# Security scan
node tools/security-scanner.js ../contracts/VaultProofNFT.sol
```

## MCP Configuration

Add to your MCP client configuration (e.g., Claude Desktop):

```json
{
  "mcpServers": {
    "unykorn-validator": {
      "command": "node",
      "args": ["/path/to/unykorn-mainnet-1337/mcp-server/index.js"]
    }
  }
}
```

## Available Tools

### 1. validate_contract

Validates Solidity contract against best practices.

```json
{
  "tool": "validate_contract",
  "arguments": {
    "contractPath": "./contracts/SystemConfig.sol",
    "contractName": "SystemConfig",
    "checks": ["reentrancy", "access-control", "gas"]
  }
}
```

### 2. optimize_gas

Analyzes contract for gas optimization opportunities.

```json
{
  "tool": "optimize_gas",
  "arguments": {
    "contractPath": "./contracts/CollateralManager.sol",
    "contractName": "CollateralManager",
    "threshold": 1000
  }
}
```

### 3. scan_security

Performs comprehensive security vulnerability scan.

```json
{
  "tool": "scan_security",
  "arguments": {
    "contractPath": "./contracts/VaultProofNFT.sol",
    "severity": "all"
  }
}
```

### 4. analyze_compliance

Analyzes contract for regulatory compliance.

```json
{
  "tool": "analyze_compliance",
  "arguments": {
    "contractPath": "./contracts/ComplianceRegistry.sol",
    "jurisdiction": "US"
  }
}
```

### 5. batch_validate

Validates multiple contracts in batch.

```json
{
  "tool": "batch_validate",
  "arguments": {
    "contractsDir": "./contracts",
    "pattern": "*.sol"
  }
}
```

### 6. generate_report

Generates comprehensive validation report.

```json
{
  "tool": "generate_report",
  "arguments": {
    "projectRoot": "/path/to/project",
    "format": "markdown"
  }
}
```

## Output Format

All tools return structured JSON with:

```json
{
  "contractName": "SystemConfig",
  "timestamp": "2025-11-24T12:00:00.000Z",
  "passed": 5,
  "warnings": 2,
  "failures": 0,
  "overallStatus": "✅ PASSED WITH WARNINGS",
  "checks": [
    {
      "name": "reentrancy",
      "status": "passed",
      "message": "✅ Reentrancy protection detected"
    }
  ]
}
```

## Development

```bash
# Run in development mode with auto-reload
npm run dev

# Run tests
npm test
```

## Logging

Logs are written to:
- `../logs/mcp-error.log` - Error logs
- `../logs/mcp-combined.log` - All logs

## License

MIT
