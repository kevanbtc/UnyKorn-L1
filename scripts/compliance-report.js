#!/usr/bin/env node

/**
 * Unykorn RWA Platform - Compliance Reporting Generator
 * 
 * Automated compliance report generation for regulatory requirements:
 * - Transaction history exports (CSV, JSON, PDF)
 * - KYC status reports by jurisdiction
 * - Audit trail queries (blacklist, mint, burn events)
 * - Regulatory summaries (US SEC, EU MiCA, Global)
 * 
 * Usage:
 *   node scripts/compliance-report.js --report [type] --output [path]
 * 
 * Report Types:
 *   transactions   - Full transaction history
 *   kyc-status     - User compliance status
 *   audit-trail    - Event logs with signatures
 *   regulatory     - Jurisdiction-specific summaries
 *   all            - Generate all reports
 */

const { ethers } = require('hardhat');
const fs = require('fs');
const path = require('path');
const PDFDocument = require('pdfkit');
const { Parser } = require('json2csv');

// Configuration
const REPORT_OUTPUT_DIR = path.join(__dirname, '..', 'reports', 'compliance');
const RPC_URL = process.env.RPC_URL || 'http://3.226.97.70:8545';
const JURISDICTIONS = ['US', 'EU', 'UK', 'APAC', 'GLOBAL'];

// Contract addresses (loaded from deployments)
const DEPLOYMENTS_PATH = path.join(__dirname, '..', 'deployments', 'unykorn-mainnet-1337.json');

// Ensure output directory exists
if (!fs.existsSync(REPORT_OUTPUT_DIR)) {
  fs.mkdirSync(REPORT_OUTPUT_DIR, { recursive: true });
}

/**
 * Main compliance report generator
 */
async function main() {
  console.log('🔍 Unykorn Compliance Report Generator');
  console.log('═══════════════════════════════════════\n');

  const args = parseArgs();
  
  // Connect to mainnet
  const provider = new ethers.JsonRpcProvider(RPC_URL);
  const currentBlock = await provider.getBlockNumber();
  console.log(`✓ Connected to Unykorn Mainnet (Block: ${currentBlock})\n`);

  // Load contract deployments
  const deployments = loadDeployments();
  
  // Generate requested reports
  const timestamp = new Date().toISOString().split('T')[0];
  
  if (args.report === 'all' || args.report === 'transactions') {
    await generateTransactionReport(provider, deployments, timestamp, args.output);
  }
  
  if (args.report === 'all' || args.report === 'kyc-status') {
    await generateKYCReport(provider, deployments, timestamp, args.output);
  }
  
  if (args.report === 'all' || args.report === 'audit-trail') {
    await generateAuditTrailReport(provider, deployments, timestamp, args.output);
  }
  
  if (args.report === 'all' || args.report === 'regulatory') {
    await generateRegulatoryReport(provider, deployments, timestamp, args.output);
  }

  console.log('\n✅ Compliance report generation complete');
}

/**
 * Generate transaction history report
 */
async function generateTransactionReport(provider, deployments, timestamp, outputPath) {
  console.log('📊 Generating Transaction History Report...');
  
  const stablecoin = await ethers.getContractAt('UnyUSDStablecoin', deployments.UnyUSDStablecoin);
  const rwaToken = await ethers.getContractAt('FractionalRWA', deployments.FractionalRWA);
  
  // Query Transfer events
  const transferFilter = stablecoin.filters.Transfer();
  const transfers = await stablecoin.queryFilter(transferFilter, 0, 'latest');
  
  const transactions = [];
  
  for (const event of transfers) {
    const block = await event.getBlock();
    const tx = await event.getTransaction();
    
    transactions.push({
      timestamp: new Date(block.timestamp * 1000).toISOString(),
      blockNumber: event.blockNumber,
      transactionHash: event.transactionHash,
      from: event.args.from,
      to: event.args.to,
      amount: ethers.formatUnits(event.args.value, 18),
      token: 'UnyUSD',
      gasUsed: tx.gasLimit.toString(),
      gasPrice: ethers.formatUnits(tx.gasPrice || 0n, 'gwei')
    });
  }
  
  // Export to multiple formats
  const basePath = outputPath || REPORT_OUTPUT_DIR;
  
  // CSV Export
  const csvParser = new Parser({ fields: Object.keys(transactions[0] || {}) });
  const csvData = csvParser.parse(transactions);
  const csvPath = path.join(basePath, `transactions-${timestamp}.csv`);
  fs.writeFileSync(csvPath, csvData);
  console.log(`  ✓ CSV: ${csvPath}`);
  
  // JSON Export
  const jsonPath = path.join(basePath, `transactions-${timestamp}.json`);
  fs.writeFileSync(jsonPath, JSON.stringify(transactions, null, 2));
  console.log(`  ✓ JSON: ${jsonPath}`);
  
  // PDF Export
  const pdfPath = path.join(basePath, `transactions-${timestamp}.pdf`);
  await generateTransactionPDF(transactions, pdfPath, timestamp);
  console.log(`  ✓ PDF: ${pdfPath}`);
  
  console.log(`  📈 Total Transactions: ${transactions.length}\n`);
}

/**
 * Generate KYC status report
 */
async function generateKYCReport(provider, deployments, timestamp, outputPath) {
  console.log('🔐 Generating KYC Status Report...');
  
  const compliance = await ethers.getContractAt('ComplianceRegistry', deployments.ComplianceRegistry);
  
  // Query AddressVerified events
  const verifiedFilter = compliance.filters.AddressVerified();
  const verifiedEvents = await compliance.queryFilter(verifiedFilter, 0, 'latest');
  
  // Query AddressBlacklisted events
  const blacklistFilter = compliance.filters.AddressBlacklisted();
  const blacklistEvents = await compliance.queryFilter(blacklistFilter, 0, 'latest');
  
  const kycRecords = [];
  
  for (const event of verifiedEvents) {
    const block = await event.getBlock();
    
    // Check if address is currently blacklisted
    const isBlacklisted = await compliance.isBlacklisted(event.args.user);
    const jurisdiction = event.args.jurisdiction || 'UNKNOWN';
    
    kycRecords.push({
      address: event.args.user,
      jurisdiction: jurisdiction,
      verifiedAt: new Date(block.timestamp * 1000).toISOString(),
      blockNumber: event.blockNumber,
      isBlacklisted: isBlacklisted,
      status: isBlacklisted ? 'SUSPENDED' : 'ACTIVE',
      complianceLevel: event.args.level || 'BASIC'
    });
  }
  
  // Group by jurisdiction
  const byJurisdiction = {};
  for (const jurisdiction of JURISDICTIONS) {
    byJurisdiction[jurisdiction] = kycRecords.filter(r => r.jurisdiction === jurisdiction);
  }
  
  // Export reports
  const basePath = outputPath || REPORT_OUTPUT_DIR;
  
  // Full CSV
  const csvParser = new Parser({ fields: Object.keys(kycRecords[0] || {}) });
  const csvData = csvParser.parse(kycRecords);
  const csvPath = path.join(basePath, `kyc-status-${timestamp}.csv`);
  fs.writeFileSync(csvPath, csvData);
  console.log(`  ✓ CSV: ${csvPath}`);
  
  // Per-jurisdiction JSON
  for (const [jurisdiction, records] of Object.entries(byJurisdiction)) {
    const jsonPath = path.join(basePath, `kyc-${jurisdiction}-${timestamp}.json`);
    fs.writeFileSync(jsonPath, JSON.stringify({
      jurisdiction,
      totalUsers: records.length,
      activeUsers: records.filter(r => r.status === 'ACTIVE').length,
      suspendedUsers: records.filter(r => r.status === 'SUSPENDED').length,
      records
    }, null, 2));
    console.log(`  ✓ ${jurisdiction}: ${jsonPath}`);
  }
  
  // Summary PDF
  const pdfPath = path.join(basePath, `kyc-summary-${timestamp}.pdf`);
  await generateKYCPDF(kycRecords, byJurisdiction, pdfPath, timestamp);
  console.log(`  ✓ PDF: ${pdfPath}`);
  
  console.log(`  👥 Total KYC Records: ${kycRecords.length}\n`);
}

/**
 * Generate audit trail report
 */
async function generateAuditTrailReport(provider, deployments, timestamp, outputPath) {
  console.log('📜 Generating Audit Trail Report...');
  
  const stablecoin = await ethers.getContractAt('UnyUSDStablecoin', deployments.UnyUSDStablecoin);
  const compliance = await ethers.getContractAt('ComplianceRegistry', deployments.ComplianceRegistry);
  
  const auditEvents = [];
  
  // Minting events
  const mintFilter = stablecoin.filters.Transfer(ethers.ZeroAddress);
  const mints = await stablecoin.queryFilter(mintFilter, 0, 'latest');
  
  for (const event of mints) {
    const block = await event.getBlock();
    const tx = await event.getTransaction();
    
    auditEvents.push({
      timestamp: new Date(block.timestamp * 1000).toISOString(),
      blockNumber: event.blockNumber,
      transactionHash: event.transactionHash,
      eventType: 'MINT',
      contract: 'UnyUSDStablecoin',
      initiator: tx.from,
      recipient: event.args.to,
      amount: ethers.formatUnits(event.args.value, 18),
      signature: tx.data.slice(0, 10)
    });
  }
  
  // Burning events
  const burnFilter = stablecoin.filters.Transfer(null, ethers.ZeroAddress);
  const burns = await stablecoin.queryFilter(burnFilter, 0, 'latest');
  
  for (const event of burns) {
    const block = await event.getBlock();
    const tx = await event.getTransaction();
    
    auditEvents.push({
      timestamp: new Date(block.timestamp * 1000).toISOString(),
      blockNumber: event.blockNumber,
      transactionHash: event.transactionHash,
      eventType: 'BURN',
      contract: 'UnyUSDStablecoin',
      initiator: tx.from,
      recipient: event.args.from,
      amount: ethers.formatUnits(event.args.value, 18),
      signature: tx.data.slice(0, 10)
    });
  }
  
  // Blacklist events
  const blacklistFilter = compliance.filters.AddressBlacklisted();
  const blacklists = await compliance.queryFilter(blacklistFilter, 0, 'latest');
  
  for (const event of blacklists) {
    const block = await event.getBlock();
    const tx = await event.getTransaction();
    
    auditEvents.push({
      timestamp: new Date(block.timestamp * 1000).toISOString(),
      blockNumber: event.blockNumber,
      transactionHash: event.transactionHash,
      eventType: 'BLACKLIST',
      contract: 'ComplianceRegistry',
      initiator: tx.from,
      recipient: event.args.user,
      amount: 'N/A',
      signature: tx.data.slice(0, 10)
    });
  }
  
  // Sort by timestamp (newest first)
  auditEvents.sort((a, b) => new Date(b.timestamp) - new Date(a.timestamp));
  
  // Export reports
  const basePath = outputPath || REPORT_OUTPUT_DIR;
  
  // CSV with all events
  const csvParser = new Parser({ fields: Object.keys(auditEvents[0] || {}) });
  const csvData = csvParser.parse(auditEvents);
  const csvPath = path.join(basePath, `audit-trail-${timestamp}.csv`);
  fs.writeFileSync(csvPath, csvData);
  console.log(`  ✓ CSV: ${csvPath}`);
  
  // JSON grouped by event type
  const grouped = {
    mints: auditEvents.filter(e => e.eventType === 'MINT'),
    burns: auditEvents.filter(e => e.eventType === 'BURN'),
    blacklists: auditEvents.filter(e => e.eventType === 'BLACKLIST')
  };
  const jsonPath = path.join(basePath, `audit-trail-${timestamp}.json`);
  fs.writeFileSync(jsonPath, JSON.stringify(grouped, null, 2));
  console.log(`  ✓ JSON: ${jsonPath}`);
  
  // PDF summary
  const pdfPath = path.join(basePath, `audit-trail-${timestamp}.pdf`);
  await generateAuditPDF(auditEvents, grouped, pdfPath, timestamp);
  console.log(`  ✓ PDF: ${pdfPath}`);
  
  console.log(`  📋 Total Audit Events: ${auditEvents.length}\n`);
}

/**
 * Generate regulatory summary report
 */
async function generateRegulatoryReport(provider, deployments, timestamp, outputPath) {
  console.log('🏛️  Generating Regulatory Summary Report...');
  
  const stablecoin = await ethers.getContractAt('UnyUSDStablecoin', deployments.UnyUSDStablecoin);
  const compliance = await ethers.getContractAt('ComplianceRegistry', deployments.ComplianceRegistry);
  const collateral = await ethers.getContractAt('CollateralManager', deployments.CollateralManager);
  
  // Collect key metrics
  const totalSupply = await stablecoin.totalSupply();
  const supplyCap = await stablecoin.supplyCap();
  const collateralRatio = await collateral.getCollateralRatio();
  
  // Query events for regulatory summary
  const transferFilter = stablecoin.filters.Transfer();
  const transfers = await stablecoin.queryFilter(transferFilter, 0, 'latest');
  
  const verifiedFilter = compliance.filters.AddressVerified();
  const verifiedUsers = await compliance.queryFilter(verifiedFilter, 0, 'latest');
  
  const blacklistFilter = compliance.filters.AddressBlacklisted();
  const blacklistedUsers = await compliance.queryFilter(blacklistFilter, 0, 'latest');
  
  // Calculate totals
  const totalTransfers = transfers.length;
  const totalVolume = transfers.reduce((sum, event) => {
    return sum + ethers.formatUnits(event.args.value, 18);
  }, 0);
  
  // Regulatory framework compliance
  const regulatorySummary = {
    reportDate: new Date().toISOString(),
    blockHeight: await provider.getBlockNumber(),
    platform: 'Unykorn RWA Platform',
    chainId: 1337,
    
    // US SEC Compliance
    usSEC: {
      framework: 'Securities Act 1933, Investment Company Act 1940',
      tokenClassification: 'Security Token (Fractional RWA)',
      registrationStatus: 'Regulation D 506(c) Exemption',
      accreditedInvestorRequirement: true,
      kycAmlCompliance: true,
      verifiedUsers: verifiedUsers.filter(e => e.args.jurisdiction === 'US').length,
      transferRestrictions: 'Whitelist-based, blacklist enforcement'
    },
    
    // EU MiCA Compliance
    euMiCA: {
      framework: 'Markets in Crypto-Assets Regulation (MiCA)',
      tokenType: 'Asset-Referenced Token (ART)',
      issuancePermit: 'Required - Applied',
      reserveRequirements: 'Minimum 100% collateralization',
      currentCollateralRatio: ethers.formatUnits(collateralRatio, 16) + '%',
      verifiedUsers: verifiedUsers.filter(e => e.args.jurisdiction === 'EU').length,
      redemptionRights: 'On-demand redemption with 24h processing'
    },
    
    // UK FCA Compliance
    ukFCA: {
      framework: 'Financial Services and Markets Act 2000',
      tokenClassification: 'Specified Investment (Article 77A)',
      registrationStatus: 'Cryptoasset Firm Registration',
      verifiedUsers: verifiedUsers.filter(e => e.args.jurisdiction === 'UK').length,
      antimonyLaundering: 'MLR 2017 Compliant',
      consumerProtection: 'FCA Conduct of Business Sourcebook'
    },
    
    // Global AML/CFT
    globalAML: {
      framework: 'FATF Recommendations',
      travelRuleCompliance: 'VASP-to-VASP data exchange',
      screeningProvider: 'On-chain compliance oracle',
      riskAssessment: 'Transaction Monitoring System (TMS)',
      blacklistedAddresses: blacklistedUsers.length,
      sanctionsScreening: 'OFAC/EU/UN Lists'
    },
    
    // Platform Statistics
    platformMetrics: {
      totalSupply: ethers.formatUnits(totalSupply, 18) + ' UnyUSD',
      supplyCap: ethers.formatUnits(supplyCap, 18) + ' UnyUSD',
      utilizationRate: ((Number(totalSupply) / Number(supplyCap)) * 100).toFixed(2) + '%',
      collateralRatio: ethers.formatUnits(collateralRatio, 16) + '%',
      totalTransactions: totalTransfers,
      totalVolume: totalVolume + ' UnyUSD',
      verifiedUsers: verifiedUsers.length,
      suspendedUsers: blacklistedUsers.length
    }
  };
  
  // Export report
  const basePath = outputPath || REPORT_OUTPUT_DIR;
  
  // JSON full report
  const jsonPath = path.join(basePath, `regulatory-summary-${timestamp}.json`);
  fs.writeFileSync(jsonPath, JSON.stringify(regulatorySummary, null, 2));
  console.log(`  ✓ JSON: ${jsonPath}`);
  
  // PDF executive summary
  const pdfPath = path.join(basePath, `regulatory-summary-${timestamp}.pdf`);
  await generateRegulatorPDF(regulatorySummary, pdfPath, timestamp);
  console.log(`  ✓ PDF: ${pdfPath}`);
  
  console.log(`  ⚖️  Regulatory Frameworks: US SEC, EU MiCA, UK FCA, FATF\n`);
}

/**
 * PDF generation helpers
 */
async function generateTransactionPDF(transactions, pdfPath, timestamp) {
  const doc = new PDFDocument({ margin: 50 });
  doc.pipe(fs.createWriteStream(pdfPath));
  
  // Header
  doc.fontSize(20).text('Unykorn RWA Platform', { align: 'center' });
  doc.fontSize(16).text('Transaction History Report', { align: 'center' });
  doc.fontSize(10).text(`Generated: ${timestamp}`, { align: 'center' });
  doc.moveDown(2);
  
  // Summary
  doc.fontSize(12).text(`Total Transactions: ${transactions.length}`, { underline: true });
  doc.moveDown();
  
  // Transaction table (first 50)
  const displayTxs = transactions.slice(0, 50);
  displayTxs.forEach((tx, idx) => {
    doc.fontSize(8).text(`${idx + 1}. ${tx.timestamp} | ${tx.from.slice(0, 10)}...${tx.from.slice(-8)} → ${tx.to.slice(0, 10)}...${tx.to.slice(-8)} | ${tx.amount} ${tx.token}`);
  });
  
  if (transactions.length > 50) {
    doc.moveDown();
    doc.fontSize(10).text(`... and ${transactions.length - 50} more transactions (see CSV for full list)`);
  }
  
  doc.end();
}

async function generateKYCPDF(kycRecords, byJurisdiction, pdfPath, timestamp) {
  const doc = new PDFDocument({ margin: 50 });
  doc.pipe(fs.createWriteStream(pdfPath));
  
  // Header
  doc.fontSize(20).text('Unykorn RWA Platform', { align: 'center' });
  doc.fontSize(16).text('KYC Status Summary', { align: 'center' });
  doc.fontSize(10).text(`Generated: ${timestamp}`, { align: 'center' });
  doc.moveDown(2);
  
  // Overall summary
  doc.fontSize(14).text('Overall Statistics', { underline: true });
  doc.fontSize(10).text(`Total KYC Records: ${kycRecords.length}`);
  doc.text(`Active Users: ${kycRecords.filter(r => r.status === 'ACTIVE').length}`);
  doc.text(`Suspended Users: ${kycRecords.filter(r => r.status === 'SUSPENDED').length}`);
  doc.moveDown(2);
  
  // By jurisdiction
  doc.fontSize(14).text('By Jurisdiction', { underline: true });
  for (const [jurisdiction, records] of Object.entries(byJurisdiction)) {
    doc.fontSize(12).text(`${jurisdiction}: ${records.length} users`);
    doc.fontSize(10).text(`  Active: ${records.filter(r => r.status === 'ACTIVE').length}`);
    doc.text(`  Suspended: ${records.filter(r => r.status === 'SUSPENDED').length}`);
    doc.moveDown();
  }
  
  doc.end();
}

async function generateAuditPDF(auditEvents, grouped, pdfPath, timestamp) {
  const doc = new PDFDocument({ margin: 50 });
  doc.pipe(fs.createWriteStream(pdfPath));
  
  // Header
  doc.fontSize(20).text('Unykorn RWA Platform', { align: 'center' });
  doc.fontSize(16).text('Audit Trail Report', { align: 'center' });
  doc.fontSize(10).text(`Generated: ${timestamp}`, { align: 'center' });
  doc.moveDown(2);
  
  // Event summary
  doc.fontSize(14).text('Event Summary', { underline: true });
  doc.fontSize(10).text(`Total Events: ${auditEvents.length}`);
  doc.text(`Mint Events: ${grouped.mints.length}`);
  doc.text(`Burn Events: ${grouped.burns.length}`);
  doc.text(`Blacklist Events: ${grouped.blacklists.length}`);
  doc.moveDown(2);
  
  // Recent events (last 20)
  doc.fontSize(14).text('Recent Events', { underline: true });
  const recentEvents = auditEvents.slice(0, 20);
  recentEvents.forEach((event, idx) => {
    doc.fontSize(8).text(`${idx + 1}. [${event.eventType}] ${event.timestamp} | ${event.transactionHash.slice(0, 20)}... | ${event.amount}`);
  });
  
  doc.end();
}

async function generateRegulatorPDF(summary, pdfPath, timestamp) {
  const doc = new PDFDocument({ margin: 50 });
  doc.pipe(fs.createWriteStream(pdfPath));
  
  // Header
  doc.fontSize(20).text('Unykorn RWA Platform', { align: 'center' });
  doc.fontSize(16).text('Regulatory Compliance Summary', { align: 'center' });
  doc.fontSize(10).text(`Generated: ${timestamp}`, { align: 'center' });
  doc.moveDown(2);
  
  // Platform metrics
  doc.fontSize(14).text('Platform Overview', { underline: true });
  doc.fontSize(10).text(`Total Supply: ${summary.platformMetrics.totalSupply}`);
  doc.text(`Collateral Ratio: ${summary.platformMetrics.collateralRatio}`);
  doc.text(`Total Transactions: ${summary.platformMetrics.totalTransactions}`);
  doc.text(`Verified Users: ${summary.platformMetrics.verifiedUsers}`);
  doc.moveDown(2);
  
  // US SEC
  doc.fontSize(14).text('US SEC Compliance', { underline: true });
  doc.fontSize(10).text(`Framework: ${summary.usSEC.framework}`);
  doc.text(`Classification: ${summary.usSEC.tokenClassification}`);
  doc.text(`Verified US Users: ${summary.usSEC.verifiedUsers}`);
  doc.moveDown();
  
  // EU MiCA
  doc.fontSize(14).text('EU MiCA Compliance', { underline: true });
  doc.fontSize(10).text(`Framework: ${summary.euMiCA.framework}`);
  doc.text(`Token Type: ${summary.euMiCA.tokenType}`);
  doc.text(`Collateral Ratio: ${summary.euMiCA.currentCollateralRatio}`);
  doc.text(`Verified EU Users: ${summary.euMiCA.verifiedUsers}`);
  doc.moveDown();
  
  // Global AML
  doc.fontSize(14).text('Global AML/CFT', { underline: true });
  doc.fontSize(10).text(`Framework: ${summary.globalAML.framework}`);
  doc.text(`Blacklisted Addresses: ${summary.globalAML.blacklistedAddresses}`);
  doc.text(`Sanctions Screening: ${summary.globalAML.sanctionsScreening}`);
  
  doc.end();
}

/**
 * Helper functions
 */
function loadDeployments() {
  if (!fs.existsSync(DEPLOYMENTS_PATH)) {
    console.error(`❌ Deployment file not found: ${DEPLOYMENTS_PATH}`);
    console.error('   Run deployment scripts first: npx hardhat run scripts/deploy/00_setup.js --network mainnet');
    process.exit(1);
  }
  
  return JSON.parse(fs.readFileSync(DEPLOYMENTS_PATH, 'utf8'));
}

function parseArgs() {
  const args = process.argv.slice(2);
  const parsed = {
    report: 'all',
    output: REPORT_OUTPUT_DIR
  };
  
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--report' && args[i + 1]) {
      parsed.report = args[i + 1];
      i++;
    } else if (args[i] === '--output' && args[i + 1]) {
      parsed.output = args[i + 1];
      i++;
    } else if (args[i] === '--help') {
      printHelp();
      process.exit(0);
    }
  }
  
  return parsed;
}

function printHelp() {
  console.log(`
Unykorn Compliance Report Generator

Usage:
  node scripts/compliance-report.js [options]

Options:
  --report [type]     Report type to generate (default: all)
                      Types: transactions, kyc-status, audit-trail, regulatory, all
  --output [path]     Output directory for reports (default: reports/compliance/)
  --help              Show this help message

Examples:
  # Generate all reports
  node scripts/compliance-report.js

  # Generate only transaction history
  node scripts/compliance-report.js --report transactions

  # Generate KYC report to custom directory
  node scripts/compliance-report.js --report kyc-status --output ./my-reports

Environment Variables:
  RPC_URL             Unykorn Mainnet RPC URL (default: http://3.226.97.70:8545)
  `);
}

// Execute
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error('❌ Error:', error);
    process.exit(1);
  });
