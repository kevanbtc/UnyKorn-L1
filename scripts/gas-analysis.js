const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

/**
 * Gas Analysis Script
 * Analyzes all contracts for gas optimization opportunities
 * Generates comprehensive reports with actionable recommendations
 */

const CONTRACTS_DIR = path.join(__dirname, '../contracts');
const REPORTS_DIR = path.join(__dirname, '../reports');
const MCP_GAS_TOOL = path.join(__dirname, '../mcp-server/tools/gas-optimizer.js');

// Contract priorities for analysis
const CONTRACT_PRIORITIES = {
  HIGH: ['UnyUSDStablecoin.sol', 'CollateralManager.sol', 'FractionalRWA.sol'],
  MEDIUM: ['VaultProofNFT.sol', 'ComplianceRegistry.sol'],
  LOW: ['SystemConfig.sol', 'UnykornRWABase.sol']
};

class GasAnalyzer {
  constructor() {
    this.results = [];
    this.totalSavings = 0;
    this.ensureDirectories();
  }

  ensureDirectories() {
    if (!fs.existsSync(REPORTS_DIR)) {
      fs.mkdirSync(REPORTS_DIR, { recursive: true });
    }
  }

  /**
   * Load and parse a Solidity contract file
   */
  loadContract(filePath) {
    try {
      const content = fs.readFileSync(filePath, 'utf8');
      return {
        name: path.basename(filePath, '.sol'),
        path: filePath,
        content,
        size: content.length,
        lines: content.split('\n').length
      };
    } catch (error) {
      console.error(`❌ Failed to load ${filePath}:`, error.message);
      return null;
    }
  }

  /**
   * Analyze a single contract for gas optimization opportunities
   */
  async analyzeContract(contract) {
    console.log(`\n🔍 Analyzing ${contract.name}...`);
    
    try {
      // Import the MCP gas optimizer tool dynamically
      const { optimizeGas } = require(MCP_GAS_TOOL);
      
      const result = await optimizeGas(contract.content, {
        threshold: 500, // Report opportunities saving 500+ gas
        includeMinorOptimizations: true
      });

      const priority = this.getContractPriority(contract.name + '.sol');
      
      return {
        contract: contract.name,
        priority,
        path: contract.path,
        linesOfCode: contract.lines,
        fileSize: contract.size,
        analysis: result,
        timestamp: new Date().toISOString()
      };
    } catch (error) {
      console.error(`❌ Analysis failed for ${contract.name}:`, error.message);
      return {
        contract: contract.name,
        error: error.message,
        timestamp: new Date().toISOString()
      };
    }
  }

  /**
   * Get contract priority level
   */
  getContractPriority(filename) {
    if (CONTRACT_PRIORITIES.HIGH.includes(filename)) return 'HIGH';
    if (CONTRACT_PRIORITIES.MEDIUM.includes(filename)) return 'MEDIUM';
    return 'LOW';
  }

  /**
   * Analyze all contracts in the contracts directory
   */
  async analyzeAll() {
    console.log('🚀 Starting comprehensive gas analysis...\n');
    console.log('=' .repeat(80));

    // Find all Solidity files
    const contractFiles = this.findContracts(CONTRACTS_DIR);
    console.log(`\n📁 Found ${contractFiles.length} contracts to analyze`);

    // Analyze each contract
    for (const file of contractFiles) {
      const contract = this.loadContract(file);
      if (contract) {
        const result = await this.analyzeContract(contract);
        this.results.push(result);
        
        // Track total savings
        if (result.analysis && result.analysis.totalPotentialSavings) {
          this.totalSavings += result.analysis.totalPotentialSavings;
        }
      }
    }

    console.log('\n' + '='.repeat(80));
    console.log(`✅ Analysis complete! Total potential savings: ${this.totalSavings.toLocaleString()} gas`);
  }

  /**
   * Recursively find all .sol files
   */
  findContracts(dir) {
    let contracts = [];
    const items = fs.readdirSync(dir);

    for (const item of items) {
      const fullPath = path.join(dir, item);
      const stat = fs.statSync(fullPath);

      if (stat.isDirectory()) {
        contracts = contracts.concat(this.findContracts(fullPath));
      } else if (item.endsWith('.sol')) {
        contracts.push(fullPath);
      }
    }

    return contracts;
  }

  /**
   * Generate Markdown report
   */
  generateMarkdownReport() {
    const date = new Date().toISOString().split('T')[0];
    const reportPath = path.join(REPORTS_DIR, `gas-optimization-${date}.md`);

    let markdown = `# Gas Optimization Report\n\n`;
    markdown += `**Generated:** ${new Date().toLocaleString()}\n\n`;
    markdown += `**Total Contracts Analyzed:** ${this.results.length}\n\n`;
    markdown += `**Total Potential Savings:** ${this.totalSavings.toLocaleString()} gas\n\n`;
    markdown += `---\n\n`;

    // Executive Summary
    markdown += `## Executive Summary\n\n`;
    const highPriority = this.results.filter(r => r.priority === 'HIGH' && r.analysis);
    const mediumPriority = this.results.filter(r => r.priority === 'MEDIUM' && r.analysis);
    const lowPriority = this.results.filter(r => r.priority === 'LOW' && r.analysis);

    markdown += `- **High Priority Contracts:** ${highPriority.length} (most frequently used)\n`;
    markdown += `- **Medium Priority Contracts:** ${mediumPriority.length}\n`;
    markdown += `- **Low Priority Contracts:** ${lowPriority.length}\n\n`;

    // Priority breakdown
    const highSavings = highPriority.reduce((sum, r) => sum + (r.analysis?.totalPotentialSavings || 0), 0);
    const mediumSavings = mediumPriority.reduce((sum, r) => sum + (r.analysis?.totalPotentialSavings || 0), 0);
    const lowSavings = lowPriority.reduce((sum, r) => sum + (r.analysis?.totalPotentialSavings || 0), 0);

    markdown += `| Priority | Contracts | Potential Savings |\n`;
    markdown += `|----------|-----------|-------------------|\n`;
    markdown += `| 🔴 HIGH | ${highPriority.length} | ${highSavings.toLocaleString()} gas |\n`;
    markdown += `| 🟡 MEDIUM | ${mediumPriority.length} | ${mediumSavings.toLocaleString()} gas |\n`;
    markdown += `| 🟢 LOW | ${lowPriority.length} | ${lowSavings.toLocaleString()} gas |\n\n`;

    // Detailed results by priority
    markdown += `---\n\n## Detailed Analysis\n\n`;

    const priorityOrder = ['HIGH', 'MEDIUM', 'LOW'];
    for (const priority of priorityOrder) {
      const contracts = this.results.filter(r => r.priority === priority);
      if (contracts.length === 0) continue;

      const emoji = priority === 'HIGH' ? '🔴' : priority === 'MEDIUM' ? '🟡' : '🟢';
      markdown += `### ${emoji} ${priority} Priority Contracts\n\n`;

      for (const result of contracts) {
        markdown += this.formatContractResult(result);
      }
    }

    // Recommendations
    markdown += `---\n\n## Implementation Recommendations\n\n`;
    markdown += `### Quick Wins (< 1 hour implementation)\n\n`;
    markdown += this.generateQuickWins();
    
    markdown += `\n### Medium Effort (1-4 hours implementation)\n\n`;
    markdown += this.generateMediumEffort();
    
    markdown += `\n### Complex Refactors (4+ hours implementation)\n\n`;
    markdown += this.generateComplexRefactors();

    // Save report
    fs.writeFileSync(reportPath, markdown, 'utf8');
    console.log(`\n📄 Markdown report saved: ${reportPath}`);
    
    return reportPath;
  }

  /**
   * Format individual contract result
   */
  formatContractResult(result) {
    let md = `#### ${result.contract}\n\n`;
    
    if (result.error) {
      md += `❌ **Analysis Failed:** ${result.error}\n\n`;
      return md;
    }

    const analysis = result.analysis;
    if (!analysis) {
      md += `⚠️ No analysis data available\n\n`;
      return md;
    }

    md += `- **Lines of Code:** ${result.linesOfCode}\n`;
    md += `- **Total Potential Savings:** ${(analysis.totalPotentialSavings || 0).toLocaleString()} gas\n`;
    md += `- **Opportunities Found:** ${(analysis.opportunities || []).length}\n\n`;

    if (analysis.opportunities && analysis.opportunities.length > 0) {
      md += `**Optimization Opportunities:**\n\n`;
      
      for (const opp of analysis.opportunities) {
        md += `- **${opp.category}** (${opp.estimatedSavings.toLocaleString()} gas)\n`;
        md += `  - ${opp.description}\n`;
        if (opp.example) {
          md += `  - Example: \`${opp.example}\`\n`;
        }
        md += `\n`;
      }
    } else {
      md += `✅ **No optimization opportunities found** - contract is well-optimized!\n\n`;
    }

    return md;
  }

  /**
   * Generate quick win recommendations
   */
  generateQuickWins() {
    let md = '';
    let count = 0;

    for (const result of this.results) {
      if (!result.analysis || !result.analysis.opportunities) continue;
      
      const quickWins = result.analysis.opportunities.filter(opp => 
        opp.category === 'Function Visibility' || 
        opp.category === 'Immutable Variables' ||
        (opp.estimatedSavings < 5000 && opp.category === 'Storage Optimization')
      );

      for (const opp of quickWins) {
        count++;
        md += `${count}. **${result.contract}** - ${opp.category}\n`;
        md += `   - Savings: ${opp.estimatedSavings.toLocaleString()} gas\n`;
        md += `   - ${opp.description}\n\n`;
      }
    }

    return md || '✅ No quick wins identified - all contracts are well-optimized!\n';
  }

  /**
   * Generate medium effort recommendations
   */
  generateMediumEffort() {
    let md = '';
    let count = 0;

    for (const result of this.results) {
      if (!result.analysis || !result.analysis.opportunities) continue;
      
      const mediumEffort = result.analysis.opportunities.filter(opp => 
        opp.category === 'Loop Optimization' || 
        opp.category === 'Short Circuiting' ||
        (opp.estimatedSavings >= 5000 && opp.estimatedSavings < 20000)
      );

      for (const opp of mediumEffort) {
        count++;
        md += `${count}. **${result.contract}** - ${opp.category}\n`;
        md += `   - Savings: ${opp.estimatedSavings.toLocaleString()} gas\n`;
        md += `   - ${opp.description}\n\n`;
      }
    }

    return md || '✅ No medium effort optimizations needed!\n';
  }

  /**
   * Generate complex refactor recommendations
   */
  generateComplexRefactors() {
    let md = '';
    let count = 0;

    for (const result of this.results) {
      if (!result.analysis || !result.analysis.opportunities) continue;
      
      const complex = result.analysis.opportunities.filter(opp => 
        opp.category === 'Storage Packing' || 
        opp.category === 'SLOAD Reduction' ||
        opp.estimatedSavings >= 20000
      );

      for (const opp of complex) {
        count++;
        md += `${count}. **${result.contract}** - ${opp.category}\n`;
        md += `   - Savings: ${opp.estimatedSavings.toLocaleString()} gas\n`;
        md += `   - ${opp.description}\n\n`;
      }
    }

    return md || '✅ No complex refactors required!\n';
  }

  /**
   * Generate JSON report for programmatic consumption
   */
  generateJSONReport() {
    const date = new Date().toISOString().split('T')[0];
    const reportPath = path.join(REPORTS_DIR, `gas-optimization-${date}.json`);

    const jsonReport = {
      metadata: {
        generatedAt: new Date().toISOString(),
        totalContracts: this.results.length,
        totalPotentialSavings: this.totalSavings,
        version: '1.0.0'
      },
      summary: {
        byPriority: {
          high: this.results.filter(r => r.priority === 'HIGH').length,
          medium: this.results.filter(r => r.priority === 'MEDIUM').length,
          low: this.results.filter(r => r.priority === 'LOW').length
        },
        savingsByPriority: {
          high: this.results.filter(r => r.priority === 'HIGH')
            .reduce((sum, r) => sum + (r.analysis?.totalPotentialSavings || 0), 0),
          medium: this.results.filter(r => r.priority === 'MEDIUM')
            .reduce((sum, r) => sum + (r.analysis?.totalPotentialSavings || 0), 0),
          low: this.results.filter(r => r.priority === 'LOW')
            .reduce((sum, r) => sum + (r.analysis?.totalPotentialSavings || 0), 0)
        }
      },
      results: this.results
    };

    fs.writeFileSync(reportPath, JSON.stringify(jsonReport, null, 2), 'utf8');
    console.log(`📊 JSON report saved: ${reportPath}`);
    
    return reportPath;
  }

  /**
   * Generate CSV report for spreadsheet import
   */
  generateCSVReport() {
    const date = new Date().toISOString().split('T')[0];
    const reportPath = path.join(REPORTS_DIR, `gas-optimization-${date}.csv`);

    let csv = 'Contract,Priority,Lines of Code,Total Savings (gas),Opportunities Count,Status\n';

    for (const result of this.results) {
      const contract = result.contract;
      const priority = result.priority || 'N/A';
      const loc = result.linesOfCode || 0;
      const savings = result.analysis?.totalPotentialSavings || 0;
      const oppCount = result.analysis?.opportunities?.length || 0;
      const status = result.error ? 'ERROR' : savings === 0 ? 'OPTIMIZED' : 'NEEDS_REVIEW';

      csv += `"${contract}","${priority}",${loc},${savings},${oppCount},"${status}"\n`;
    }

    fs.writeFileSync(reportPath, csv, 'utf8');
    console.log(`📈 CSV report saved: ${reportPath}`);
    
    return reportPath;
  }

  /**
   * Print summary to console
   */
  printSummary() {
    console.log('\n' + '='.repeat(80));
    console.log('📊 GAS ANALYSIS SUMMARY');
    console.log('='.repeat(80));
    console.log(`\n✅ Contracts Analyzed: ${this.results.length}`);
    console.log(`💰 Total Potential Savings: ${this.totalSavings.toLocaleString()} gas\n`);

    const byPriority = {
      HIGH: this.results.filter(r => r.priority === 'HIGH'),
      MEDIUM: this.results.filter(r => r.priority === 'MEDIUM'),
      LOW: this.results.filter(r => r.priority === 'LOW')
    };

    console.log('Priority Breakdown:');
    console.log(`  🔴 HIGH:   ${byPriority.HIGH.length} contracts`);
    console.log(`  🟡 MEDIUM: ${byPriority.MEDIUM.length} contracts`);
    console.log(`  🟢 LOW:    ${byPriority.LOW.length} contracts\n`);

    console.log('Top Optimization Opportunities:');
    const allOpportunities = [];
    for (const result of this.results) {
      if (result.analysis && result.analysis.opportunities) {
        for (const opp of result.analysis.opportunities) {
          allOpportunities.push({
            contract: result.contract,
            ...opp
          });
        }
      }
    }

    const sorted = allOpportunities.sort((a, b) => b.estimatedSavings - a.estimatedSavings);
    for (let i = 0; i < Math.min(5, sorted.length); i++) {
      const opp = sorted[i];
      console.log(`  ${i + 1}. ${opp.contract} - ${opp.category}: ${opp.estimatedSavings.toLocaleString()} gas`);
    }

    console.log('\n' + '='.repeat(80));
  }
}

// Main execution
async function main() {
  const analyzer = new GasAnalyzer();
  
  try {
    await analyzer.analyzeAll();
    analyzer.printSummary();
    
    // Generate all report formats
    console.log('\n📝 Generating reports...');
    analyzer.generateMarkdownReport();
    analyzer.generateJSONReport();
    analyzer.generateCSVReport();
    
    console.log('\n✅ All reports generated successfully!\n');
  } catch (error) {
    console.error('\n❌ Gas analysis failed:', error);
    process.exit(1);
  }
}

// CLI support
if (require.main === module) {
  main();
}

module.exports = { GasAnalyzer };
