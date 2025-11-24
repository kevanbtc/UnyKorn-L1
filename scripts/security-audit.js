#!/usr/bin/env node

/**
 * Security Analysis Suite
 * 
 * Comprehensive security scanner integrating:
 * - Slither (static analysis)
 * - Mythril (symbolic execution)
 * - MCP Security Scanner (custom vulnerability detection)
 * - Gas analysis
 * - Compliance checks
 * 
 * Generates unified security audit report
 */

const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

const CONTRACTS_DIR = path.join(__dirname, '../contracts');
const REPORTS_DIR = path.join(__dirname, '../reports/security');
const MCP_DIR = path.join(__dirname, '../mcp-server');

// High-value contracts requiring thorough analysis
const CRITICAL_CONTRACTS = [
  'SystemConfig.sol',
  'ComplianceRegistry.sol',
  'CollateralManager.sol',
  'UnyUSDStablecoin.sol',
  'FractionalRWA.sol',
  'VaultProofNFT.sol'
];

class SecurityAnalyzer {
  constructor() {
    this.results = {
      timestamp: new Date().toISOString(),
      summary: {
        critical: 0,
        high: 0,
        medium: 0,
        low: 0,
        informational: 0
      },
      tools: {
        slither: { status: 'pending', findings: [] },
        mythril: { status: 'pending', findings: [] },
        mcpScanner: { status: 'pending', findings: [] }
      },
      contractReports: []
    };
    
    this.ensureDirectories();
  }

  ensureDirectories() {
    if (!fs.existsSync(REPORTS_DIR)) {
      fs.mkdirSync(REPORTS_DIR, { recursive: true });
    }
  }

  /**
   * Check if security tools are installed
   */
  checkDependencies() {
    console.log('🔍 Checking security tool dependencies...\n');
    
    const checks = {
      python: false,
      slither: false,
      mythril: false,
      node: false,
      mcpServer: false
    };

    // Check Python
    try {
      execSync('python --version', { stdio: 'pipe' });
      checks.python = true;
      console.log('✅ Python installed');
    } catch (e) {
      try {
        execSync('python3 --version', { stdio: 'pipe' });
        checks.python = true;
        console.log('✅ Python3 installed');
      } catch (e2) {
        console.log('❌ Python not found - install Python 3.8+');
      }
    }

    // Check Slither
    try {
      execSync('slither --version', { stdio: 'pipe' });
      checks.slither = true;
      console.log('✅ Slither installed');
    } catch (e) {
      console.log('❌ Slither not found - run: pip install slither-analyzer');
    }

    // Check Mythril
    try {
      execSync('myth version', { stdio: 'pipe' });
      checks.mythril = true;
      console.log('✅ Mythril installed');
    } catch (e) {
      console.log('❌ Mythril not found - run: pip install mythril');
    }

    // Check Node.js
    try {
      execSync('node --version', { stdio: 'pipe' });
      checks.node = true;
      console.log('✅ Node.js installed');
    } catch (e) {
      console.log('❌ Node.js not found');
    }

    // Check MCP Server
    if (fs.existsSync(path.join(MCP_DIR, 'package.json'))) {
      checks.mcpServer = true;
      console.log('✅ MCP Server configured');
    } else {
      console.log('❌ MCP Server not found');
    }

    const allReady = Object.values(checks).every(v => v);
    console.log(`\n${allReady ? '✅' : '⚠️'} Dependency check ${allReady ? 'passed' : 'incomplete'}\n`);
    
    return checks;
  }

  /**
   * Run Slither static analysis
   */
  async runSlither() {
    console.log('🕷️  Running Slither analysis...\n');
    
    try {
      const outputPath = path.join(REPORTS_DIR, 'slither-report.json');
      
      // Run Slither with JSON output
      const cmd = `slither . --json ${outputPath} --exclude-dependencies --filter-paths "node_modules|test|lib"`;
      
      try {
        execSync(cmd, { 
          stdio: 'pipe',
          cwd: path.join(__dirname, '..')
        });
      } catch (error) {
        // Slither returns non-zero on findings, which is expected
        if (!fs.existsSync(outputPath)) {
          throw new Error('Slither failed to generate report');
        }
      }

      // Parse results
      if (fs.existsSync(outputPath)) {
        const report = JSON.parse(fs.readFileSync(outputPath, 'utf8'));
        
        this.results.tools.slither.status = 'completed';
        this.results.tools.slither.findings = report.results?.detectors || [];
        
        // Count by severity
        for (const finding of this.results.tools.slither.findings) {
          const impact = finding.impact?.toLowerCase() || 'informational';
          
          if (impact === 'high') this.results.summary.high++;
          else if (impact === 'medium') this.results.summary.medium++;
          else if (impact === 'low') this.results.summary.low++;
          else this.results.summary.informational++;
        }

        console.log(`✅ Slither analysis complete: ${this.results.tools.slither.findings.length} findings`);
      }
    } catch (error) {
      console.error(`❌ Slither analysis failed: ${error.message}`);
      this.results.tools.slither.status = 'failed';
      this.results.tools.slither.error = error.message;
    }
  }

  /**
   * Run Mythril symbolic execution
   */
  async runMythril() {
    console.log('🔮 Running Mythril analysis...\n');
    
    try {
      for (const contractFile of CRITICAL_CONTRACTS) {
        const contractPath = path.join(CONTRACTS_DIR, contractFile);
        
        if (!fs.existsSync(contractPath)) {
          console.log(`⚠️ Skipping ${contractFile} - not found`);
          continue;
        }

        console.log(`  Analyzing ${contractFile}...`);
        
        const outputPath = path.join(REPORTS_DIR, `mythril-${contractFile.replace('.sol', '')}.json`);
        
        try {
          const cmd = `myth analyze ${contractPath} --solv 0.8.28 -o json`;
          const output = execSync(cmd, { 
            stdio: 'pipe',
            timeout: 300000, // 5 minute timeout per contract
            cwd: path.join(__dirname, '..')
          }).toString();
          
          fs.writeFileSync(outputPath, output);
          
          // Parse findings
          const report = JSON.parse(output);
          if (report.issues) {
            for (const issue of report.issues) {
              const severity = issue.severity?.toLowerCase() || 'informational';
              
              if (severity === 'high') this.results.summary.high++;
              else if (severity === 'medium') this.results.summary.medium++;
              else if (severity === 'low') this.results.summary.low++;
              else this.results.summary.informational++;
              
              this.results.tools.mythril.findings.push({
                contract: contractFile,
                ...issue
              });
            }
          }
          
          console.log(`  ✅ ${contractFile} analyzed`);
        } catch (error) {
          console.log(`  ⚠️ ${contractFile} analysis timed out or failed`);
        }
      }
      
      this.results.tools.mythril.status = 'completed';
      console.log(`✅ Mythril analysis complete: ${this.results.tools.mythril.findings.length} findings\n`);
    } catch (error) {
      console.error(`❌ Mythril analysis failed: ${error.message}`);
      this.results.tools.mythril.status = 'failed';
      this.results.tools.mythril.error = error.message;
    }
  }

  /**
   * Run MCP Security Scanner
   */
  async runMCPScanner() {
    console.log('🤖 Running MCP Security Scanner...\n');
    
    try {
      // Import MCP scanner
      const scannerPath = path.join(MCP_DIR, 'tools/security-scanner.js');
      
      if (!fs.existsSync(scannerPath)) {
        throw new Error('MCP Security Scanner not found');
      }

      const { scanSecurity } = require(scannerPath);
      
      for (const contractFile of CRITICAL_CONTRACTS) {
        const contractPath = path.join(CONTRACTS_DIR, contractFile);
        
        if (!fs.existsSync(contractPath)) {
          console.log(`⚠️ Skipping ${contractFile} - not found`);
          continue;
        }

        console.log(`  Scanning ${contractFile}...`);
        
        const sourceCode = fs.readFileSync(contractPath, 'utf8');
        const result = await scanSecurity(sourceCode, contractFile.replace('.sol', ''));
        
        // Save individual report
        const outputPath = path.join(REPORTS_DIR, `mcp-${contractFile.replace('.sol', '')}.json`);
        fs.writeFileSync(outputPath, JSON.stringify(result, null, 2));
        
        // Add to findings
        if (result.vulnerabilities) {
          for (const vuln of result.vulnerabilities) {
            const severity = vuln.severity?.toLowerCase() || 'informational';
            
            if (severity === 'critical') this.results.summary.critical++;
            else if (severity === 'high') this.results.summary.high++;
            else if (severity === 'medium') this.results.summary.medium++;
            else if (severity === 'low') this.results.summary.low++;
            else this.results.summary.informational++;
            
            this.results.tools.mcpScanner.findings.push({
              contract: contractFile,
              ...vuln
            });
          }
        }
        
        console.log(`  ✅ ${contractFile} scanned (${result.summary?.total || 0} issues)`);
      }
      
      this.results.tools.mcpScanner.status = 'completed';
      console.log(`✅ MCP Scanner complete: ${this.results.tools.mcpScanner.findings.length} findings\n`);
    } catch (error) {
      console.error(`❌ MCP Scanner failed: ${error.message}`);
      this.results.tools.mcpScanner.status = 'failed';
      this.results.tools.mcpScanner.error = error.message;
    }
  }

  /**
   * Generate comprehensive security report
   */
  generateReport() {
    console.log('📝 Generating comprehensive security report...\n');
    
    const date = new Date().toISOString().split('T')[0];
    const reportPath = path.join(REPORTS_DIR, `security-audit-${date}.md`);
    
    let md = `# Security Audit Report\n\n`;
    md += `**Generated:** ${new Date().toLocaleString()}\n\n`;
    md += `**Analysis Tools:**\n`;
    md += `- 🕷️ Slither (Static Analysis): ${this.results.tools.slither.status}\n`;
    md += `- 🔮 Mythril (Symbolic Execution): ${this.results.tools.mythril.status}\n`;
    md += `- 🤖 MCP Security Scanner (Custom Rules): ${this.results.tools.mcpScanner.status}\n\n`;
    md += `---\n\n`;

    // Executive Summary
    md += `## Executive Summary\n\n`;
    
    const totalFindings = Object.values(this.results.summary).reduce((a, b) => a + b, 0);
    md += `**Total Findings:** ${totalFindings}\n\n`;
    
    md += `| Severity | Count |\n`;
    md += `|----------|-------|\n`;
    md += `| 🔴 Critical | ${this.results.summary.critical} |\n`;
    md += `| 🟠 High | ${this.results.summary.high} |\n`;
    md += `| 🟡 Medium | ${this.results.summary.medium} |\n`;
    md += `| 🟢 Low | ${this.results.summary.low} |\n`;
    md += `| ℹ️ Informational | ${this.results.summary.informational} |\n\n`;

    // Risk Level
    let riskLevel = '✅ LOW RISK';
    if (this.results.summary.critical > 0) riskLevel = '🔴 CRITICAL RISK';
    else if (this.results.summary.high > 3) riskLevel = '🟠 HIGH RISK';
    else if (this.results.summary.high > 0 || this.results.summary.medium > 5) riskLevel = '🟡 MEDIUM RISK';
    
    md += `**Overall Risk Level:** ${riskLevel}\n\n`;
    md += `---\n\n`;

    // Slither Findings
    if (this.results.tools.slither.findings.length > 0) {
      md += `## 🕷️ Slither Findings\n\n`;
      
      const grouped = {};
      for (const finding of this.results.tools.slither.findings) {
        const impact = finding.impact || 'Informational';
        if (!grouped[impact]) grouped[impact] = [];
        grouped[impact].push(finding);
      }
      
      for (const [impact, findings] of Object.entries(grouped)) {
        md += `### ${impact} Impact (${findings.length})\n\n`;
        
        for (const finding of findings.slice(0, 10)) { // Limit to top 10 per category
          md += `#### ${finding.check}\n\n`;
          md += `- **Description:** ${finding.description}\n`;
          md += `- **Confidence:** ${finding.confidence}\n`;
          if (finding.elements && finding.elements[0]) {
            md += `- **Location:** ${finding.elements[0].source_mapping?.filename_short}:${finding.elements[0].source_mapping?.lines?.[0]}\n`;
          }
          md += `\n`;
        }
      }
    }

    // Mythril Findings
    if (this.results.tools.mythril.findings.length > 0) {
      md += `## 🔮 Mythril Findings\n\n`;
      
      for (const finding of this.results.tools.mythril.findings.slice(0, 20)) {
        md += `### ${finding.title || 'Security Issue'}\n\n`;
        md += `- **Contract:** ${finding.contract}\n`;
        md += `- **Severity:** ${finding.severity}\n`;
        md += `- **Type:** ${finding.swc || 'N/A'}\n`;
        md += `- **Description:** ${finding.description}\n\n`;
      }
    }

    // MCP Scanner Findings
    if (this.results.tools.mcpScanner.findings.length > 0) {
      md += `## 🤖 MCP Security Scanner Findings\n\n`;
      
      const grouped = {};
      for (const finding of this.results.tools.mcpScanner.findings) {
        const severity = finding.severity || 'Informational';
        if (!grouped[severity]) grouped[severity] = [];
        grouped[severity].push(finding);
      }
      
      for (const [severity, findings] of Object.entries(grouped)) {
        md += `### ${severity} Severity (${findings.length})\n\n`;
        
        for (const finding of findings) {
          md += `#### ${finding.type || 'Vulnerability'}\n\n`;
          md += `- **Contract:** ${finding.contract}\n`;
          md += `- **Description:** ${finding.description || 'N/A'}\n`;
          md += `- **Impact:** ${finding.impact || 'N/A'}\n`;
          if (finding.recommendation) {
            md += `- **Recommendation:** ${finding.recommendation}\n`;
          }
          md += `\n`;
        }
      }
    }

    // Recommendations
    md += `---\n\n## Recommendations\n\n`;
    
    if (this.results.summary.critical > 0) {
      md += `### 🚨 URGENT - Critical Issues\n\n`;
      md += `Critical vulnerabilities detected. **DO NOT DEPLOY** until resolved.\n\n`;
    }
    
    if (this.results.summary.high > 0) {
      md += `### High Priority\n\n`;
      md += `Address high-severity issues before deployment.\n\n`;
    }
    
    if (this.results.summary.medium > 0) {
      md += `### Medium Priority\n\n`;
      md += `Review and address medium-severity issues. Consider risk acceptance vs mitigation.\n\n`;
    }
    
    md += `### General Best Practices\n\n`;
    md += `1. Implement comprehensive test coverage (aim for >95%)\n`;
    md += `2. Add reentrancy guards to all state-changing functions\n`;
    md += `3. Use SafeMath for Solidity <0.8 (or verify 0.8+ usage)\n`;
    md += `4. Implement circuit breaker patterns for emergency stops\n`;
    md += `5. Add time-locks for sensitive operations\n`;
    md += `6. Conduct professional third-party audit\n`;
    md += `7. Implement multi-sig for admin operations\n`;
    md += `8. Monitor contracts post-deployment\n\n`;

    // Save report
    fs.writeFileSync(reportPath, md);
    console.log(`✅ Security report saved: ${reportPath}`);
    
    // Also save JSON
    const jsonPath = path.join(REPORTS_DIR, `security-audit-${date}.json`);
    fs.writeFileSync(jsonPath, JSON.stringify(this.results, null, 2));
    console.log(`✅ JSON report saved: ${jsonPath}`);
    
    return reportPath;
  }

  /**
   * Print summary to console
   */
  printSummary() {
    console.log('\n' + '='.repeat(80));
    console.log('🛡️  SECURITY ANALYSIS SUMMARY');
    console.log('='.repeat(80));
    
    const total = Object.values(this.results.summary).reduce((a, b) => a + b, 0);
    console.log(`\n📊 Total Findings: ${total}\n`);
    
    console.log('Severity Breakdown:');
    console.log(`  🔴 Critical:      ${this.results.summary.critical}`);
    console.log(`  🟠 High:          ${this.results.summary.high}`);
    console.log(`  🟡 Medium:        ${this.results.summary.medium}`);
    console.log(`  🟢 Low:           ${this.results.summary.low}`);
    console.log(`  ℹ️  Informational: ${this.results.summary.informational}\n`);
    
    console.log('Tool Status:');
    console.log(`  🕷️ Slither:  ${this.results.tools.slither.status} (${this.results.tools.slither.findings.length} findings)`);
    console.log(`  🔮 Mythril:  ${this.results.tools.mythril.status} (${this.results.tools.mythril.findings.length} findings)`);
    console.log(`  🤖 MCP:      ${this.results.tools.mcpScanner.status} (${this.results.tools.mcpScanner.findings.length} findings)`);
    
    console.log('\n' + '='.repeat(80));
  }
}

// Main execution
async function main() {
  console.log('🛡️  UNYKORN RWA SECURITY ANALYSIS SUITE\n');
  console.log('=' .repeat(80));
  console.log('\n');
  
  const analyzer = new SecurityAnalyzer();
  
  // Check dependencies
  const deps = analyzer.checkDependencies();
  
  // Run analyses
  try {
    if (deps.slither) {
      await analyzer.runSlither();
    } else {
      console.log('⚠️ Skipping Slither (not installed)\n');
    }
    
    if (deps.mythril) {
      await analyzer.runMythril();
    } else {
      console.log('⚠️ Skipping Mythril (not installed)\n');
    }
    
    if (deps.mcpServer && deps.node) {
      await analyzer.runMCPScanner();
    } else {
      console.log('⚠️ Skipping MCP Scanner (not available)\n');
    }
    
    // Generate reports
    analyzer.generateReport();
    analyzer.printSummary();
    
    console.log('\n✅ Security analysis complete!\n');
    
    // Exit with error if critical issues found
    if (analyzer.results.summary.critical > 0) {
      console.error('❌ CRITICAL vulnerabilities detected! Review required before deployment.\n');
      process.exit(1);
    }
  } catch (error) {
    console.error('\n❌ Security analysis failed:', error);
    process.exit(1);
  }
}

// CLI support
if (require.main === module) {
  main();
}

module.exports = { SecurityAnalyzer };
