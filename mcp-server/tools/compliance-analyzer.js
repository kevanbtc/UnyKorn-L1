/**
 * Compliance Analyzer
 * 
 * Analyzes contracts for regulatory compliance requirements:
 * - KYC/AML integration checks
 * - Transfer restrictions
 * - Jurisdiction-based controls
 * - Audit trail requirements
 * - Data privacy considerations
 */

const fs = require("fs");
const { logger } = require("../utils/logger");

async function analyzeCompliance(contractPath, jurisdiction = "GLOBAL") {
  logger.info(`Analyzing compliance for jurisdiction: ${jurisdiction}`);
  
  if (!fs.existsSync(contractPath)) {
    throw new Error(`Contract file not found: ${contractPath}`);
  }
  
  const sourceCode = fs.readFileSync(contractPath, "utf8");
  
  const complianceResults = {
    contractPath,
    jurisdiction,
    timestamp: new Date().toISOString(),
    requirements: [],
    summary: {
      met: 0,
      missing: 0,
      partial: 0
    }
  };
  
  // Run compliance checks
  checkKYCAMLIntegration(sourceCode, complianceResults, jurisdiction);
  checkTransferRestrictions(sourceCode, complianceResults, jurisdiction);
  checkAuditTrail(sourceCode, complianceResults);
  checkDataPrivacy(sourceCode, complianceResults);
  checkEmergencyControls(sourceCode, complianceResults);
  checkReportingCapability(sourceCode, complianceResults);
  
  // Calculate summary
  complianceResults.requirements.forEach(req => {
    complianceResults.summary[req.status]++;
  });
  
  complianceResults.complianceScore = calculateComplianceScore(complianceResults.summary);
  
  return complianceResults;
}

function checkKYCAMLIntegration(sourceCode, complianceResults, jurisdiction) {
  const hasComplianceRegistry = /ComplianceRegistry|KYC|AML/i.test(sourceCode);
  const hasComplianceChecks = /isCompliant|hasKYC|checkCompliance/i.test(sourceCode);
  
  if (hasComplianceRegistry && hasComplianceChecks) {
    complianceResults.requirements.push({
      category: "KYC/AML",
      requirement: "Identity verification integration",
      status: "met",
      description: "✅ Contract integrates with compliance registry for KYC/AML checks",
      evidence: "ComplianceRegistry integration detected"
    });
  } else if (hasComplianceChecks) {
    complianceResults.requirements.push({
      category: "KYC/AML",
      requirement: "Identity verification integration",
      status: "partial",
      description: "⚠️  Compliance checks present but no ComplianceRegistry",
      recommendation: "Integrate with dedicated ComplianceRegistry contract"
    });
  } else {
    complianceResults.requirements.push({
      category: "KYC/AML",
      requirement: "Identity verification integration",
      status: "missing",
      description: "❌ No KYC/AML compliance checks detected",
      recommendation: "Implement ComplianceRegistry integration for user verification",
      impact: "Required for regulated financial services"
    });
  }
}

function checkTransferRestrictions(sourceCode, complianceResults, jurisdiction) {
  const isTokenContract = /ERC20|ERC721|ERC1155|transfer/i.test(sourceCode);
  
  if (!isTokenContract) {
    return; // Not applicable
  }
  
  const hasTransferRestrictions = /require\([^)]*transfer[^)]*\)|modifier.*transfer/i.test(sourceCode);
  const checksCompliance = /isCompliant|checkTransfer/i.test(sourceCode);
  
  if (hasTransferRestrictions && checksCompliance) {
    complianceResults.requirements.push({
      category: "Transfer Controls",
      requirement: "Restricted transfers based on compliance status",
      status: "met",
      description: "✅ Transfers restricted to compliant addresses",
      evidence: "Transfer restrictions with compliance checks detected"
    });
  } else if (hasTransferRestrictions) {
    complianceResults.requirements.push({
      category: "Transfer Controls",
      requirement: "Restricted transfers based on compliance status",
      status: "partial",
      description: "⚠️  Transfer restrictions present but no compliance verification",
      recommendation: "Add compliance checks to transfer restrictions"
    });
  } else {
    complianceResults.requirements.push({
      category: "Transfer Controls",
      requirement: "Restricted transfers based on compliance status",
      status: "missing",
      description: "❌ No transfer restrictions detected",
      recommendation: "Implement transfer restrictions for compliant users only",
      impact: "Required for securities and regulated assets"
    });
  }
  
  // Jurisdiction-specific checks
  if (jurisdiction === "US") {
    checkUSSpecificRequirements(sourceCode, complianceResults);
  } else if (jurisdiction === "EU") {
    checkEUSpecificRequirements(sourceCode, complianceResults);
  }
}

function checkAuditTrail(sourceCode, complianceResults) {
  const hasEvents = /event\s+\w+/i.test(sourceCode);
  const hasStateChangeEvents = /emit\s+\w+/i.test(sourceCode);
  
  if (hasEvents && hasStateChangeEvents) {
    // Check event coverage
    const eventCount = (sourceCode.match(/event\s+\w+/gi) || []).length;
    const emitCount = (sourceCode.match(/emit\s+\w+/gi) || []).length;
    
    if (emitCount >= eventCount * 0.8) { // At least 80% of events are emitted
      complianceResults.requirements.push({
        category: "Audit Trail",
        requirement: "Comprehensive event logging",
        status: "met",
        description: `✅ ${eventCount} events defined, ${emitCount} emit statements`,
        evidence: "Comprehensive event emissions for audit trail"
      });
    } else {
      complianceResults.requirements.push({
        category: "Audit Trail",
        requirement: "Comprehensive event logging",
        status: "partial",
        description: `⚠️  Events defined but not consistently emitted (${emitCount}/${eventCount})`,
        recommendation: "Emit events for all state changes"
      });
    }
  } else {
    complianceResults.requirements.push({
      category: "Audit Trail",
      requirement: "Comprehensive event logging",
      status: "missing",
      description: "❌ Insufficient event logging for audit trail",
      recommendation: "Define and emit events for all critical operations",
      impact: "Required for regulatory audits and compliance reporting"
    });
  }
}

function checkDataPrivacy(sourceCode, complianceResults) {
  // Check for PII storage
  const hasPIIFields = /name|email|address\s+string|ssn|taxId/i.test(sourceCode);
  const hasOffChainReference = /ipfs|cid|hash/i.test(sourceCode);
  
  if (hasPIIFields && !hasOffChainReference) {
    complianceResults.requirements.push({
      category: "Data Privacy",
      requirement: "PII protection (GDPR, CCPA)",
      status: "missing",
      description: "❌ Potential PII stored on-chain without protection",
      recommendation: "Store PII off-chain (IPFS) and only store hashes on-chain",
      impact: "GDPR/CCPA compliance requires data minimization"
    });
  } else if (hasPIIFields && hasOffChainReference) {
    complianceResults.requirements.push({
      category: "Data Privacy",
      requirement: "PII protection (GDPR, CCPA)",
      status: "met",
      description: "✅ Off-chain storage reference detected for sensitive data",
      evidence: "IPFS/CID references for off-chain data storage"
    });
  } else {
    complianceResults.requirements.push({
      category: "Data Privacy",
      requirement: "PII protection (GDPR, CCPA)",
      status: "met",
      description: "✅ No PII stored on-chain",
      evidence: "Contract does not store personally identifiable information"
    });
  }
}

function checkEmergencyControls(sourceCode, complianceResults) {
  const hasPausable = /Pausable|pause|unpause/i.test(sourceCode);
  const hasEmergencyRole = /EMERGENCY|PAUSER|emergency/i.test(sourceCode);
  
  if (hasPausable && hasEmergencyRole) {
    complianceResults.requirements.push({
      category: "Emergency Controls",
      requirement: "Emergency pause mechanism",
      status: "met",
      description: "✅ Pausable contract with emergency role",
      evidence: "Emergency pause controls implemented"
    });
  } else if (hasPausable) {
    complianceResults.requirements.push({
      category: "Emergency Controls",
      requirement: "Emergency pause mechanism",
      status: "partial",
      description: "⚠️  Pausable but no dedicated emergency role",
      recommendation: "Create EMERGENCY_ROLE for pause operations"
    });
  } else {
    complianceResults.requirements.push({
      category: "Emergency Controls",
      requirement: "Emergency pause mechanism",
      status: "missing",
      description: "❌ No emergency pause mechanism",
      recommendation: "Implement Pausable pattern for emergency situations",
      impact: "Required for incident response and regulatory compliance"
    });
  }
}

function checkReportingCapability(sourceCode, complianceResults) {
  const hasViewFunctions = /function\s+\w+\([^)]*\)\s+(external|public)\s+view\s+returns/gi.test(sourceCode);
  const hasQueryFunctions = /getReport|getHistory|getAudit|getTotalSupply/i.test(sourceCode);
  
  if (hasViewFunctions && hasQueryFunctions) {
    complianceResults.requirements.push({
      category: "Reporting",
      requirement: "Regulatory reporting capability",
      status: "met",
      description: "✅ View functions available for regulatory reporting",
      evidence: "Query functions for compliance reporting detected"
    });
  } else if (hasViewFunctions) {
    complianceResults.requirements.push({
      category: "Reporting",
      requirement: "Regulatory reporting capability",
      status: "partial",
      description: "⚠️  View functions present but limited reporting capability",
      recommendation: "Add dedicated reporting functions (getTotalSupply, getUserBalance, etc.)"
    });
  } else {
    complianceResults.requirements.push({
      category: "Reporting",
      requirement: "Regulatory reporting capability",
      status: "missing",
      description: "❌ No reporting functions available",
      recommendation: "Implement view functions for regulatory reporting",
      impact: "Required for tax reporting and regulatory filings"
    });
  }
}

function checkUSSpecificRequirements(sourceCode, complianceResults) {
  // SEC regulations: Accredited investor verification
  const hasAccreditedCheck = /accredited|Accredited|investor/i.test(sourceCode);
  
  complianceResults.requirements.push({
    category: "US Compliance",
    requirement: "Accredited investor verification (Reg D)",
    status: hasAccreditedCheck ? "met" : "missing",
    description: hasAccreditedCheck
      ? "✅ Accredited investor checks detected"
      : "❌ No accredited investor verification",
    recommendation: hasAccreditedCheck ? null : "Add accredited investor status to ComplianceRegistry",
    impact: "Required for Regulation D exemptions (SEC)"
  });
}

function checkEUSpecificRequirements(sourceCode, complianceResults) {
  // MiCA regulations: Whitelist capability
  const hasWhitelist = /whitelist|Whitelist|allowlist/i.test(sourceCode);
  
  complianceResults.requirements.push({
    category: "EU Compliance",
    requirement: "Whitelist capability (MiCA)",
    status: hasWhitelist ? "met" : "missing",
    description: hasWhitelist
      ? "✅ Whitelist functionality detected"
      : "❌ No whitelist capability",
    recommendation: hasWhitelist ? null : "Implement whitelist for approved participants",
    impact: "Required under MiCA regulations"
  });
}

function calculateComplianceScore(summary) {
  const total = summary.met + summary.partial + summary.missing;
  if (total === 0) return "N/A";
  
  const score = ((summary.met + summary.partial * 0.5) / total) * 100;
  
  if (score >= 90) return `✅ ${score.toFixed(0)}% (Excellent)`;
  if (score >= 75) return `🟢 ${score.toFixed(0)}% (Good)`;
  if (score >= 50) return `🟡 ${score.toFixed(0)}% (Needs Improvement)`;
  return `🔴 ${score.toFixed(0)}% (Non-Compliant)`;
}

module.exports = {
  analyzeCompliance
};
