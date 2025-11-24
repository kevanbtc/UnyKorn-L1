/**
 * Gas Optimization Analyzer
 * 
 * Analyzes Solidity contracts for gas optimization opportunities:
 * - Storage slot packing
 * - Immutable/constant usage
 * - Loop optimizations
 * - SLOAD/SSTORE reduction
 * - Function visibility
 * - Short-circuiting
 */

const fs = require("fs");
const { logger } = require("../utils/logger");

async function optimizeGas(contractPathOrSource, contractName = 'Unknown', threshold = 1000) {
  logger.info(`Analyzing gas optimization for: ${contractName}`);
  
  let sourceCode;
  
  // Handle both file paths and direct source code
  if (fs.existsSync(contractPathOrSource)) {
    sourceCode = fs.readFileSync(contractPathOrSource, "utf8");
  } else {
    // Assume it's source code directly
    sourceCode = contractPathOrSource;
  }
  
  const optimizations = {
    contractName,
    contractPath: fs.existsSync(contractPathOrSource) ? contractPathOrSource : 'inline',
    timestamp: new Date().toISOString(),
    totalPotentialSavings: 0,
    opportunities: []
  };
  
  // Run optimization checks
  checkStoragePacking(sourceCode, optimizations);
  checkImmutableUsage(sourceCode, optimizations);
  checkLoopOptimizations(sourceCode, optimizations);
  checkSloadReduction(sourceCode, optimizations);
  checkFunctionVisibility(sourceCode, optimizations);
  checkShortCircuiting(sourceCode, optimizations);
  
  // Filter by threshold
  optimizations.opportunities = optimizations.opportunities.filter(
    opt => opt.estimatedSavings >= threshold
  );
  
  optimizations.totalPotentialSavings = optimizations.opportunities.reduce(
    (sum, opt) => sum + opt.estimatedSavings,
    0
  );
  
  return optimizations;
}

function checkStoragePacking(sourceCode, optimizations) {
  const structRegex = /struct\s+(\w+)\s*{([^}]+)}/g;
  let match;
  
  while ((match = structRegex.exec(sourceCode)) !== null) {
    const structName = match[1];
    const structBody = match[2];
    
    // Parse struct fields
    const fields = [];
    const fieldRegex = /(\w+)\s+(\w+);/g;
    let fieldMatch;
    
    while ((fieldMatch = fieldRegex.exec(structBody)) !== null) {
      fields.push({ type: fieldMatch[1], name: fieldMatch[2] });
    }
    
    // Check if optimization possible
    const hasLargeTypes = fields.some(f => f.type === "uint256" || f.type === "address");
    const hasMultipleFields = fields.length > 1;
    
    if (hasLargeTypes && hasMultipleFields) {
      const currentSlots = Math.ceil(fields.length); // Rough estimate
      const optimizedSlots = Math.ceil(fields.length / 2); // Assuming packing possible
      
      if (currentSlots > optimizedSlots) {
        optimizations.opportunities.push({
          type: "storage-packing",
          severity: "medium",
          location: `struct ${structName}`,
          description: `Storage slot optimization possible in struct ${structName}`,
          recommendation: "Use smaller uint types (uint96, uint64, uint32) where possible to pack multiple variables into single storage slots",
          estimatedSavings: (currentSlots - optimizedSlots) * 20000, // 20k gas per SSTORE saved
          example: `// Instead of:\nstruct ${structName} {\n  uint256 field1;\n  uint256 field2;\n}\n\n// Consider:\nstruct ${structName} {\n  uint96 field1;\n  uint96 field2;\n  uint64 field3; // All fit in 1 slot\n}`
        });
      }
    }
  }
}

function checkImmutableUsage(sourceCode, optimizations) {
  const stateVarRegex = /(\w+)\s+(public|private|internal)?\s+(\w+)\s*;/g;
  let match;
  
  const constructorRegex = /constructor\([^)]*\)\s*[^{]*{([^}]+)}/;
  const constructorMatch = sourceCode.match(constructorRegex);
  const constructorBody = constructorMatch ? constructorMatch[1] : "";
  
  while ((match = stateVarRegex.exec(sourceCode)) !== null) {
    const varType = match[1];
    const varName = match[3];
    
    // Check if variable is set in constructor and never modified elsewhere
    const setInConstructor = new RegExp(`${varName}\\s*=`, "g").test(constructorBody);
    const modifiedElsewhere = sourceCode.split("constructor")[1]?.includes(`${varName} =`);
    const isImmutable = /immutable/.test(sourceCode.substring(match.index, match.index + 100));
    
    if (setInConstructor && !modifiedElsewhere && !isImmutable) {
      optimizations.opportunities.push({
        type: "immutable-usage",
        severity: "low",
        location: `Variable: ${varName}`,
        description: `Variable ${varName} can be marked as immutable`,
        recommendation: `Declare as immutable: ${varType} immutable ${varName};`,
        estimatedSavings: 2100, // SLOAD saved per access
        example: `// Before:\n${varType} ${varName};\n\n// After:\n${varType} immutable ${varName};`
      });
    }
  }
}

function checkLoopOptimizations(sourceCode, optimizations) {
  const loopRegex = /for\s*\(([^)]+)\)\s*{([^}]+)}/g;
  let match;
  
  while ((match = loopRegex.exec(sourceCode)) !== null) {
    const loopHeader = match[1];
    const loopBody = match[2];
    
    // Check for array.length in condition
    if (/\.length/.test(loopHeader)) {
      optimizations.opportunities.push({
        type: "loop-optimization",
        severity: "low",
        location: "Loop condition",
        description: "Array length accessed in loop condition",
        recommendation: "Cache array length in a local variable before the loop",
        estimatedSavings: 100, // per iteration
        example: `// Before:\nfor (uint i = 0; i < array.length; i++) { ... }\n\n// After:\nuint length = array.length;\nfor (uint i = 0; i < length; i++) { ... }`
      });
    }
    
    // Check for i++ vs ++i
    if (/i\+\+/.test(loopHeader)) {
      optimizations.opportunities.push({
        type: "loop-optimization",
        severity: "low",
        location: "Loop increment",
        description: "Post-increment (i++) costs more gas than pre-increment (++i)",
        recommendation: "Use ++i instead of i++",
        estimatedSavings: 5, // per iteration
        example: `// Before:\nfor (uint i = 0; i < length; i++) { ... }\n\n// After:\nfor (uint i = 0; i < length; ++i) { ... }`
      });
    }
  }
}

function checkSloadReduction(sourceCode, optimizations) {
  const functionRegex = /function\s+(\w+)\([^)]*\)[^{]*{([^}]+)}/g;
  let match;
  
  while ((match = functionRegex.exec(sourceCode)) !== null) {
    const functionName = match[1];
    const functionBody = match[2];
    
    // Find storage variable accesses
    const storageVars = {};
    const storageAccessRegex = /(\w+)\s*\.\s*(\w+)/g;
    let accessMatch;
    
    while ((accessMatch = storageAccessRegex.exec(functionBody)) !== null) {
      const varName = accessMatch[1];
      storageVars[varName] = (storageVars[varName] || 0) + 1;
    }
    
    // Check for multiple accesses without caching
    for (const [varName, count] of Object.entries(storageVars)) {
      if (count > 1 && !/memory|cache/.test(functionBody)) {
        optimizations.opportunities.push({
          type: "sload-reduction",
          severity: "medium",
          location: `Function: ${functionName}`,
          description: `Storage variable '${varName}' accessed ${count} times without caching`,
          recommendation: `Cache ${varName} in a memory variable at the start of the function`,
          estimatedSavings: (count - 1) * 2100, // SLOAD costs 2100 gas
          example: `// Before:\nfunction ${functionName}() {\n  require(${varName}.field > 0);\n  ${varName}.field++;\n}\n\n// After:\nfunction ${functionName}() {\n  Type memory cached = ${varName};\n  require(cached.field > 0);\n  cached.field++;\n  ${varName} = cached;\n}`
        });
      }
    }
  }
}

function checkFunctionVisibility(sourceCode, optimizations) {
  const functionRegex = /function\s+(\w+)\([^)]*\)\s+(public|external)/g;
  let match;
  
  while ((match = functionRegex.exec(sourceCode)) !== null) {
    const functionName = match[1];
    const visibility = match[2];
    
    // Check if function is only called internally
    const internalCallRegex = new RegExp(`this\\.${functionName}\\(`, "g");
    const externalCallRegex = new RegExp(`\\.${functionName}\\(`, "g");
    
    const hasInternalCalls = internalCallRegex.test(sourceCode);
    const hasExternalCalls = externalCallRegex.test(sourceCode);
    
    if (visibility === "public" && !hasInternalCalls && !hasExternalCalls) {
      optimizations.opportunities.push({
        type: "function-visibility",
        severity: "low",
        location: `Function: ${functionName}`,
        description: `Function ${functionName} is public but not called internally`,
        recommendation: `Change visibility to external to save gas`,
        estimatedSavings: 100,
        example: `// Before:\nfunction ${functionName}() public { ... }\n\n// After:\nfunction ${functionName}() external { ... }`
      });
    }
  }
}

function checkShortCircuiting(sourceCode, optimizations) {
  const requireRegex = /require\(([^)]+)\)/g;
  let match;
  
  while ((match = requireRegex.exec(sourceCode)) !== null) {
    const condition = match[1];
    
    // Check for conditions that should short-circuit
    if (/&&/.test(condition)) {
      const parts = condition.split("&&").map(p => p.trim());
      
      // Check if expensive operations come first
      const hasExpensiveFirst = parts.some((part, idx) => {
        if (idx === 0) return false;
        const prevPart = parts[idx - 1];
        // Simple check: if previous part has function call or complex operation
        return /\(/.test(prevPart) && !/\(/.test(part);
      });
      
      if (hasExpensiveFirst) {
        optimizations.opportunities.push({
          type: "short-circuiting",
          severity: "low",
          location: "Require statement",
          description: "Expensive operations should come after cheap checks",
          recommendation: "Reorder conditions to fail fast on cheap checks",
          estimatedSavings: 500,
          example: `// Before:\nrequire(expensiveCheck() && msg.sender != address(0));\n\n// After:\nrequire(msg.sender != address(0) && expensiveCheck());`
        });
      }
    }
  }
}

module.exports = {
  optimizeGas
};
