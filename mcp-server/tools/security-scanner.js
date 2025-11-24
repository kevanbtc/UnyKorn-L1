/**
 * Security Scanner
 * 
 * Performs comprehensive security vulnerability scans:
 * - Reentrancy attacks
 * - Access control issues
 * - Integer overflow/underflow
 * - Denial of Service
 * - Front-running vulnerabilities
 * - Timestamp dependence
 * - Unchecked external calls
 */

const fs = require("fs");
const { logger } = require("../utils/logger");

async function scanSecurity(contractPath, severityFilter = "all") {
  logger.info(`Security scanning: ${contractPath}`);
  
  if (!fs.existsSync(contractPath)) {
    throw new Error(`Contract file not found: ${contractPath}`);
  }
  
  const sourceCode = fs.readFileSync(contractPath, "utf8");
  
  const scanResults = {
    contractPath,
    timestamp: new Date().toISOString(),
    vulnerabilities: [],
    summary: {
      critical: 0,
      high: 0,
      medium: 0,
      low: 0
    }
  };
  
  // Run security checks
  checkReentrancyVulnerability(sourceCode, scanResults);
  checkAccessControlVulnerability(sourceCode, scanResults);
  checkIntegerVulnerability(sourceCode, scanResults);
  checkDosVulnerability(sourceCode, scanResults);
  checkFrontRunningVulnerability(sourceCode, scanResults);
  checkTimestampDependence(sourceCode, scanResults);
  checkUncheckedCalls(sourceCode, scanResults);
  checkDelegateCallVulnerability(sourceCode, scanResults);
  checkTxOriginAuth(sourceCode, scanResults);
  
  // Filter by severity
  if (severityFilter !== "all") {
    scanResults.vulnerabilities = scanResults.vulnerabilities.filter(
      v => v.severity === severityFilter
    );
  }
  
  // Calculate summary
  scanResults.vulnerabilities.forEach(v => {
    scanResults.summary[v.severity]++;
  });
  
  scanResults.overallRisk = calculateOverallRisk(scanResults.summary);
  
  return scanResults;
}

function checkReentrancyVulnerability(sourceCode, scanResults) {
  const functionRegex = /function\s+(\w+)\([^)]*\)[^{]*{([^}]+)}/g;
  let match;
  
  while ((match = functionRegex.exec(sourceCode)) !== null) {
    const functionName = match[1];
    const functionBody = match[2];
    
    // Check for external calls
    const hasExternalCall = /\.call\{|\.transfer\(|\.send\(/i.test(functionBody);
    const hasNonReentrant = /nonReentrant/.test(sourceCode);
    
    if (hasExternalCall && !hasNonReentrant) {
      // Check CEI pattern
      const lines = functionBody.split("\n");
      let externalCallIndex = -1;
      let stateChangeAfterCall = false;
      
      lines.forEach((line, index) => {
        if (/\.call\{|\.transfer\(|\.send\(/i.test(line)) {
          externalCallIndex = index;
        }
        
        if (externalCallIndex !== -1 && index > externalCallIndex) {
          if (/=\s*[^=]|delete\s+|push\(|pop\(/i.test(line)) {
            stateChangeAfterCall = true;
          }
        }
      });
      
      if (stateChangeAfterCall) {
        scanResults.vulnerabilities.push({
          type: "reentrancy",
          severity: "critical",
          location: `Function: ${functionName}`,
          description: "Potential reentrancy vulnerability: State changes after external call",
          impact: "Attacker could drain contract funds through recursive calls",
          recommendation: "Add `nonReentrant` modifier or follow Checks-Effects-Interactions pattern",
          references: [
            "https://consensys.github.io/smart-contract-best-practices/attacks/reentrancy/",
            "https://docs.openzeppelin.com/contracts/4.x/api/security#ReentrancyGuard"
          ]
        });
      }
    }
  }
}

function checkAccessControlVulnerability(sourceCode, scanResults) {
  const criticalFunctions = [
    "mint", "burn", "pause", "unpause", "withdraw", "setOwner", 
    "transferOwnership", "updateFee", "setConfig"
  ];
  
  criticalFunctions.forEach(funcName => {
    const functionRegex = new RegExp(`function\\s+${funcName}\\([^)]*\\)\\s*(external|public)\\s*{([^}]*)}`, "gi");
    const match = functionRegex.exec(sourceCode);
    
    if (match) {
      const functionBody = match[2];
      const hasModifier = /onlyOwner|onlyRole|onlyAdmin|require\(msg\.sender/.test(functionBody) ||
                         /onlyOwner|onlyRole|onlyAdmin/.test(match[0]);
      
      if (!hasModifier) {
        scanResults.vulnerabilities.push({
          type: "access-control",
          severity: "critical",
          location: `Function: ${funcName}`,
          description: `Critical function '${funcName}' lacks access control`,
          impact: "Anyone can call privileged functions, leading to unauthorized actions",
          recommendation: "Add access control modifier (onlyOwner, onlyRole, or require check)",
          references: [
            "https://docs.openzeppelin.com/contracts/4.x/access-control"
          ]
        });
      }
    }
  });
}

function checkIntegerVulnerability(sourceCode, scanResults) {
  const solidityVersion = sourceCode.match(/pragma solidity\s+\^?([\d.]+)/);
  const version = solidityVersion ? solidityVersion[1] : "0.0.0";
  
  if (parseFloat(version) < 0.8) {
    const hasSafeMath = /SafeMath|using\s+SafeMath/i.test(sourceCode);
    const hasArithmetic = /[\+\-\*\/]=/i.test(sourceCode);
    
    if (hasArithmetic && !hasSafeMath) {
      scanResults.vulnerabilities.push({
        type: "integer-overflow",
        severity: "high",
        location: "Global",
        description: "Solidity < 0.8 without SafeMath usage",
        impact: "Integer overflow/underflow can lead to incorrect calculations",
        recommendation: "Upgrade to Solidity 0.8+ or use OpenZeppelin's SafeMath",
        references: [
          "https://consensys.github.io/smart-contract-best-practices/attacks/insecure-arithmetic/"
        ]
      });
    }
  }
}

function checkDosVulnerability(sourceCode, scanResults) {
  // Check for unbounded loops
  const loopRegex = /for\s*\([^)]+\)\s*{/g;
  const loops = sourceCode.match(loopRegex) || [];
  
  if (loops.length > 0) {
    // Check if loop iterates over dynamic array
    const dynamicArrayLoops = /for\s*\([^)]+\.length[^)]*\)/gi.test(sourceCode);
    
    if (dynamicArrayLoops) {
      scanResults.vulnerabilities.push({
        type: "dos",
        severity: "medium",
        location: "Loop over dynamic array",
        description: "Unbounded loop over dynamic array can cause DoS",
        impact: "Transaction may run out of gas if array grows too large",
        recommendation: "Implement pagination or limit array size",
        references: [
          "https://consensys.github.io/smart-contract-best-practices/attacks/denial-of-service/"
        ]
      });
    }
  }
  
  // Check for external calls in loops
  if (/for\s*\([^)]+\)\s*{[^}]*\.call\{/gi.test(sourceCode)) {
    scanResults.vulnerabilities.push({
      type: "dos",
      severity: "high",
      location: "External call in loop",
      description: "External calls inside loops can cause DoS",
      impact: "Single failing external call can block entire loop execution",
      recommendation: "Avoid external calls in loops or implement continue-on-error pattern",
      references: []
    });
  }
}

function checkFrontRunningVulnerability(sourceCode, scanResults) {
  // Check for price-sensitive operations without protection
  const hasPriceOperations = /price|swap|trade|buy|sell/i.test(sourceCode);
  const hasSlippageProtection = /slippage|minAmount|maxPrice/i.test(sourceCode);
  
  if (hasPriceOperations && !hasSlippageProtection) {
    scanResults.vulnerabilities.push({
      type: "front-running",
      severity: "medium",
      location: "Price-sensitive operations",
      description: "Price-sensitive operations without slippage protection",
      impact: "Transactions can be front-run, causing financial loss",
      recommendation: "Implement slippage protection (minAmountOut, deadline, etc.)",
      references: [
        "https://consensys.github.io/smart-contract-best-practices/attacks/frontrunning/"
      ]
    });
  }
}

function checkTimestampDependence(sourceCode, scanResults) {
  const hasBlockTimestamp = /block\.timestamp|now\b/gi.test(sourceCode);
  const usedInCriticalLogic = hasBlockTimestamp && /require|if\s*\(/.test(sourceCode);
  
  if (usedInCriticalLogic) {
    // Check if used for randomness
    if (/random|rand|lottery/i.test(sourceCode)) {
      scanResults.vulnerabilities.push({
        type: "timestamp-dependence",
        severity: "high",
        location: "Timestamp used for randomness",
        description: "block.timestamp used for randomness generation",
        impact: "Miners can manipulate timestamp within ~15 seconds",
        recommendation: "Use Chainlink VRF or commit-reveal scheme for randomness",
        references: [
          "https://consensys.github.io/smart-contract-best-practices/attacks/timestamp-dependence/"
        ]
      });
    } else {
      scanResults.vulnerabilities.push({
        type: "timestamp-dependence",
        severity: "low",
        location: "Timestamp in critical logic",
        description: "block.timestamp used in conditional logic",
        impact: "Miners have limited control over timestamp",
        recommendation: "Be aware of timestamp manipulation possibility (~15 second window)",
        references: []
      });
    }
  }
}

function checkUncheckedCalls(sourceCode, scanResults) {
  const callRegex = /(\w+)\.call\{?[^}]*\}?\([^)]*\)/g;
  let match;
  
  while ((match = callRegex.exec(sourceCode)) !== null) {
    const context = sourceCode.substring(match.index - 50, match.index + 100);
    const isChecked = /require\(|if\s*\(/.test(context);
    
    if (!isChecked) {
      scanResults.vulnerabilities.push({
        type: "unchecked-call",
        severity: "medium",
        location: `Call to: ${match[1]}`,
        description: "Low-level call without checking return value",
        impact: "Silent failures could lead to incorrect contract state",
        recommendation: "Check return value: require(success, \"Call failed\")",
        references: [
          "https://consensys.github.io/smart-contract-best-practices/development-recommendations/general/external-calls/"
        ]
      });
    }
  }
}

function checkDelegateCallVulnerability(sourceCode, scanResults) {
  const hasDelegateCall = /delegatecall/i.test(sourceCode);
  
  if (hasDelegateCall) {
    // Check if target address is controlled
    const hasControlledTarget = /onlyOwner|onlyRole/.test(sourceCode);
    
    if (!hasControlledTarget) {
      scanResults.vulnerabilities.push({
        type: "delegatecall",
        severity: "critical",
        location: "delegatecall usage",
        description: "delegatecall to uncontrolled address",
        impact: "Attacker can execute arbitrary code in contract's context",
        recommendation: "Restrict delegatecall targets to trusted addresses only",
        references: [
          "https://consensys.github.io/smart-contract-best-practices/attacks/delegatecall/"
        ]
      });
    } else {
      scanResults.vulnerabilities.push({
        type: "delegatecall",
        severity: "medium",
        location: "delegatecall usage",
        description: "delegatecall is inherently dangerous",
        impact: "Storage collision or unintended behavior possible",
        recommendation: "Ensure delegatecall target contract is thoroughly audited",
        references: []
      });
    }
  }
}

function checkTxOriginAuth(sourceCode, scanResults) {
  if (/tx\.origin/i.test(sourceCode)) {
    scanResults.vulnerabilities.push({
      type: "tx-origin",
      severity: "high",
      location: "tx.origin usage",
      description: "Using tx.origin for authorization",
      impact: "Vulnerable to phishing attacks where user unknowingly authorizes attacker",
      recommendation: "Use msg.sender instead of tx.origin for authorization",
      references: [
        "https://consensys.github.io/smart-contract-best-practices/development-recommendations/solidity-specific/tx-origin/"
      ]
    });
  }
}

function calculateOverallRisk(summary) {
  if (summary.critical > 0) return "🔴 CRITICAL";
  if (summary.high > 0) return "🟠 HIGH";
  if (summary.medium > 0) return "🟡 MEDIUM";
  if (summary.low > 0) return "🟢 LOW";
  return "✅ SECURE";
}

module.exports = {
  scanSecurity
};
