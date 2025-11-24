/**
 * Contract Validation Tool
 * 
 * Validates Solidity contracts against best practices:
 * - Reentrancy protection
 * - Access control
 * - Integer overflow/underflow
 * - Gas optimization
 * - Event emissions
 * - Pausability
 * - Checks-Effects-Interactions pattern
 */

const fs = require("fs");
const path = require("path");
const { logger } = require("../utils/logger");

/**
 * Validate a Solidity contract
 */
async function validateContract(contractPath, contractName, checks = null) {
  logger.info(`Validating contract: ${contractName}`);
  
  if (!fs.existsSync(contractPath)) {
    throw new Error(`Contract file not found: ${contractPath}`);
  }
  
  const sourceCode = fs.readFileSync(contractPath, "utf8");
  
  const validationResults = {
    contractName,
    contractPath,
    timestamp: new Date().toISOString(),
    passed: 0,
    warnings: 0,
    failures: 0,
    checks: []
  };
  
  // Define all checks
  const allChecks = {
    reentrancy: checkReentrancyProtection,
    "access-control": checkAccessControl,
    overflow: checkIntegerSafety,
    gas: checkGasOptimization,
    events: checkEventEmissions,
    pausability: checkPausability,
    cei: checkCEIPattern,
  };
  
  // Determine which checks to run
  const checksToRun = checks && checks.length > 0
    ? checks.filter(c => allChecks[c])
    : Object.keys(allChecks);
  
  // Run checks
  for (const checkName of checksToRun) {
    const checkFunction = allChecks[checkName];
    try {
      const result = await checkFunction(sourceCode, contractName);
      validationResults.checks.push(result);
      
      if (result.status === "passed") {
        validationResults.passed++;
      } else if (result.status === "warning") {
        validationResults.warnings++;
      } else {
        validationResults.failures++;
      }
    } catch (error) {
      logger.error(`Check ${checkName} failed:`, error);
      validationResults.checks.push({
        name: checkName,
        status: "error",
        message: error.message
      });
    }
  }
  
  // Overall status
  validationResults.overallStatus = validationResults.failures === 0
    ? (validationResults.warnings === 0 ? "✅ PASSED" : "⚠️  PASSED WITH WARNINGS")
    : "❌ FAILED";
  
  return validationResults;
}

/**
 * Check for reentrancy protection
 */
function checkReentrancyProtection(sourceCode, contractName) {
  const hasNonReentrant = /nonReentrant|ReentrancyGuard/i.test(sourceCode);
  const hasExternalCalls = /\.call\{|\.transfer\(|\.send\(|\.delegatecall\{/i.test(sourceCode);
  
  if (!hasExternalCalls) {
    return {
      name: "reentrancy",
      status: "passed",
      message: "No external calls detected - reentrancy protection not required"
    };
  }
  
  if (hasNonReentrant) {
    return {
      name: "reentrancy",
      status: "passed",
      message: "✅ Reentrancy protection (nonReentrant modifier) detected"
    };
  }
  
  return {
    name: "reentrancy",
    status: "failure",
    message: "❌ External calls detected without reentrancy protection. Add `nonReentrant` modifier or use ReentrancyGuard.",
    recommendation: "Import OpenZeppelin's ReentrancyGuard and add `nonReentrant` modifier to functions with external calls"
  };
}

/**
 * Check access control implementation
 */
function checkAccessControl(sourceCode, contractName) {
  const hasAccessControl = /AccessControl|Ownable|onlyRole|onlyOwner/i.test(sourceCode);
  const hasRestrictedFunctions = /function\s+\w+\([^)]*\)\s+(external|public)/gi.test(sourceCode);
  
  if (!hasRestrictedFunctions) {
    return {
      name: "access-control",
      status: "passed",
      message: "No public/external functions detected"
    };
  }
  
  if (hasAccessControl) {
    return {
      name: "access-control",
      status: "passed",
      message: "✅ Access control mechanisms detected (AccessControl, Ownable, or role-based)"
    };
  }
  
  return {
    name: "access-control",
    status: "warning",
    message: "⚠️  Public/external functions without clear access control. Consider adding role-based permissions.",
    recommendation: "Use OpenZeppelin's AccessControl or Ownable for admin functions"
  };
}

/**
 * Check integer overflow/underflow safety
 */
function checkIntegerSafety(sourceCode, contractName) {
  const solidityVersion = sourceCode.match(/pragma solidity\s+\^?([\d.]+)/);
  const version = solidityVersion ? solidityVersion[1] : "0.0.0";
  
  if (parseFloat(version) >= 0.8) {
    return {
      name: "overflow",
      status: "passed",
      message: "✅ Solidity 0.8+ detected - built-in overflow protection"
    };
  }
  
  const hasSafeMath = /SafeMath|using\s+SafeMath/i.test(sourceCode);
  const hasArithmetic = /[\+\-\*\/]=/i.test(sourceCode);
  
  if (hasArithmetic && !hasSafeMath) {
    return {
      name: "overflow",
      status: "failure",
      message: "❌ Arithmetic operations detected without SafeMath in Solidity < 0.8",
      recommendation: "Upgrade to Solidity 0.8+ or use SafeMath library"
    };
  }
  
  return {
    name: "overflow",
    status: "passed",
    message: "✅ SafeMath usage detected or no arithmetic operations"
  };
}

/**
 * Check gas optimization patterns
 */
function checkGasOptimization(sourceCode, contractName) {
  const issues = [];
  const suggestions = [];
  
  // Check for immutable/constant usage
  const hasStateVars = /uint|address|bool|mapping.*;\s*$/gm.test(sourceCode);
  const hasImmutable = /immutable/i.test(sourceCode);
  const hasConstant = /constant/i.test(sourceCode);
  
  if (hasStateVars && !hasImmutable && !hasConstant) {
    suggestions.push("Consider using `immutable` for constructor-set variables or `constant` for fixed values");
  }
  
  // Check for storage packing
  const structMatches = sourceCode.match(/struct\s+\w+\s*{[^}]+}/g) || [];
  structMatches.forEach(struct => {
    if (/uint256.*uint256/i.test(struct) && !/uint\d{1,2}\s/i.test(struct)) {
      suggestions.push("Storage packing opportunity: Use smaller uint types (uint96, uint64) where possible");
    }
  });
  
  // Check for loop optimizations
  const hasLoops = /for\s*\(/i.test(sourceCode);
  if (hasLoops) {
    if (/\.length/.test(sourceCode) && !/cache/i.test(sourceCode)) {
      suggestions.push("Cache array length in loops to save gas");
    }
  }
  
  // Check for redundant SLOADs
  const hasSloads = /this\.\w+\(\)|storage\s+\w+\s*=/i.test(sourceCode);
  if (hasSloads) {
    suggestions.push("Consider caching storage reads in memory variables");
  }
  
  if (suggestions.length === 0) {
    return {
      name: "gas",
      status: "passed",
      message: "✅ No obvious gas optimization issues detected"
    };
  }
  
  return {
    name: "gas",
    status: "warning",
    message: `⚠️  ${suggestions.length} gas optimization opportunity(ies) found`,
    suggestions
  };
}

/**
 * Check event emissions
 */
function checkEventEmissions(sourceCode, contractName) {
  const hasStateChanges = /function\s+\w+\([^)]*\)\s+(external|public)[^{]*{[^}]*(=\s*[^;]+;|\+\+|--)/gm.test(sourceCode);
  const hasEvents = /event\s+\w+/i.test(sourceCode);
  const hasEmits = /emit\s+\w+/i.test(sourceCode);
  
  if (!hasStateChanges) {
    return {
      name: "events",
      status: "passed",
      message: "No state-changing functions detected"
    };
  }
  
  if (hasEvents && hasEmits) {
    return {
      name: "events",
      status: "passed",
      message: "✅ Events defined and emitted"
    };
  }
  
  if (!hasEvents) {
    return {
      name: "events",
      status: "warning",
      message: "⚠️  State-changing functions without event definitions",
      recommendation: "Define and emit events for all state changes for better off-chain tracking"
    };
  }
  
  return {
    name: "events",
    status: "warning",
    message: "⚠️  Events defined but not emitted",
    recommendation: "Emit events in state-changing functions"
  };
}

/**
 * Check pausability implementation
 */
function checkPausability(sourceCode, contractName) {
  const hasPausable = /Pausable|whenNotPaused|whenPaused/i.test(sourceCode);
  const hasCriticalFunctions = /function\s+(mint|burn|transfer|withdraw|deposit)/i.test(sourceCode);
  
  if (!hasCriticalFunctions) {
    return {
      name: "pausability",
      status: "passed",
      message: "No critical functions requiring pausability"
    };
  }
  
  if (hasPausable) {
    return {
      name: "pausability",
      status: "passed",
      message: "✅ Pausability mechanism detected (Pausable contract)"
    };
  }
  
  return {
    name: "pausability",
    status: "warning",
    message: "⚠️  Critical functions without pausability mechanism",
    recommendation: "Consider adding OpenZeppelin's Pausable for emergency stops"
  };
}

/**
 * Check Checks-Effects-Interactions pattern
 */
function checkCEIPattern(sourceCode, contractName) {
  // Extract functions with external calls
  const functionRegex = /function\s+(\w+)\([^)]*\)[^{]*{([^}]+)}/g;
  let match;
  const violations = [];
  
  while ((match = functionRegex.exec(sourceCode)) !== null) {
    const functionName = match[1];
    const functionBody = match[2];
    
    // Check if function has external calls
    const hasExternalCall = /\.call\{|\.transfer\(|\.send\(/i.test(functionBody);
    
    if (hasExternalCall) {
      // Split function body into lines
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
        violations.push(functionName);
      }
    }
  }
  
  if (violations.length === 0) {
    return {
      name: "cei",
      status: "passed",
      message: "✅ Checks-Effects-Interactions pattern followed"
    };
  }
  
  return {
    name: "cei",
    status: "failure",
    message: `❌ CEI pattern violated in function(s): ${violations.join(", ")}`,
    recommendation: "Update state before external calls to prevent reentrancy",
    violations
  };
}

module.exports = {
  validateContract
};
