# 🛡️ PRIVACY OPERATIONS MANUAL

**Document:** Privacy System Daily Operations  
**Version:** 1.0  
**Phase:** 1 (Black-Box Nation-State Mode)  
**Last Updated:** November 24, 2025

---

## 📊 DAILY OPERATIONS

### Morning Checks (09:00 UTC)

**1. Verify System Solvency**

```javascript
const treasuryPrivacy = await ethers.getContractAt(
  "TreasuryPrivacy",
  TREASURY_PRIVACY_ADDRESS
);

const attestation = await treasuryPrivacy.getSolvencyAttestation();
console.log("Solvency Status:", attestation.isSolvent ? "✅ SOLVENT" : "❌ INSOLVENT");
console.log("Collateral Ratio:", (attestation.collateralRatio / 100).toFixed(2) + "%");
console.log("Last Update:", attestation.lastUpdateBlock);
```

**Expected Results:**
- Solvency: `true`
- Collateral Ratio: `>= 120.00%`
- Last Update: Within last 24 hours (< ~6,400 blocks)

**If Solvency = false:**
1. Activate emergency response team
2. Review reserve snapshot (admin only)
3. Halt UnyUSD minting
4. Investigate collateral shortfall
5. Add emergency reserves

---

**2. Check Explorer Privacy Widget**

Visit: https://scan.unykorn.org

**Verify Display:**
```
┌─────────────────────────────────┐
│ Sovereign Reserve Status        │
├─────────────────────────────────┤
│ Status: 🟢 SOLVENT              │
│ Collateral Ratio: 128.00%       │
│ Last Update: Block #18,945      │
│ Reserve Details: CONFIDENTIAL   │
└─────────────────────────────────┘
```

**If Widget Shows Errors:**
- Check RPC connection
- Verify TreasuryPrivacy address in explorer config
- Review explorer logs for call failures
- Test contract directly via web3/ethers

---

**3. Verify No Address Leakage**

**Check explorer contract list:**
- UnykornTreasury should NOT appear in public listings ✅
- TreasuryReporter should NOT appear in public listings ✅
- Privacy contracts (TreasuryPrivacy, CompliancePrivate, PrivateVaultProof) can be listed ✅

**Test privacy hardening:**
```javascript
// This should return aggregate only (no addresses)
const attestation = await treasuryPrivacy.getSolvencyAttestation();
console.log("Public sees:", attestation); // { isSolvent, collateralRatio, lastUpdateBlock, attestationHash }

// This should FAIL for non-admin
try {
  const snapshot = await treasuryPrivacy.getReserveSnapshot();
  console.log("❌ PRIVACY BREACH: Private function exposed!");
  // Alert security team immediately
} catch (error) {
  console.log("✅ Privacy intact");
}
```

---

### Weekly Operations (Monday 09:00 UTC)

**1. Generate Privacy Attestation Report**

```javascript
// Admin-only operation
const snapshot = await treasuryPrivacy.getReserveSnapshot();

const report = {
  timestamp: new Date().toISOString(),
  totalReservesUSD: snapshot.totalReservesUSD.toString(),
  totalLiabilitiesUSD: snapshot.totalLiabilitiesUSD.toString(),
  collateralRatio: ((snapshot.totalReservesUSD * 10000) / snapshot.totalLiabilitiesUSD).toString(),
  proofHash: snapshot.proofHash,
  validators: snapshot.validators
};

// Save encrypted report
fs.writeFileSync(
  `reports/privacy_report_${Date.now()}.json.enc`,
  encrypt(JSON.stringify(report))
);

// Publish HASH ONLY to IPFS (not full report)
const reportHash = ethers.keccak256(ethers.toUtf8Bytes(JSON.stringify(report)));
console.log("Weekly Report Hash:", reportHash);
// Upload reportHash to IPFS, not the actual report
```

**Distribution:**
- Encrypted report: Secure storage (off-chain database)
- Report hash: IPFS (public verification)
- Full report: Board members only (encrypted email)

---

**2. Review Compliance Proofs**

```javascript
// Get compliance statistics (admin only)
const compliancePrivate = await ethers.getContractAt(
  "CompliancePrivate",
  COMPLIANCE_PRIVATE_ADDRESS
);

// Check key addresses
const addresses = [/* list of monitored addresses */];
const results = await compliancePrivate.batchVerifyCompliance(addresses);

let compliantCount = 0;
results.forEach((isCompliant, index) => {
  if (isCompliant) compliantCount++;
});

console.log(`Compliance Status: ${compliantCount}/${addresses.length} compliant`);
```

**If Compliance Issues Detected:**
1. Review off-chain compliance database
2. Verify KYC/AML documentation current
3. Revoke non-compliant addresses if needed
4. Update compliance tier if due diligence completed

---

**3. Vault Proof Audit**

```javascript
const privateVaultProof = await ethers.getContractAt(
  "PrivateVaultProof",
  PRIVATE_VAULT_PROOF_ADDRESS
);

const totalProofs = await privateVaultProof.getTotalProofs();
console.log("Total Vault Proofs Minted:", totalProofs.toString());

// Verify random sample
const sampleIds = [1, 5, 10, 15]; // Sample vault proof IDs
const proofs = await Promise.all(
  sampleIds.map(id => privateVaultProof.getVaultProof(id))
);

proofs.forEach((proof, index) => {
  console.log(`Proof #${sampleIds[index]}:`, {
    active: proof.isActive,
    timestamp: new Date(Number(proof.timestamp) * 1000).toISOString()
  });
});
```

---

### Monthly Operations (1st of Month 09:00 UTC)

**1. Key Rotation Review**

**Check key rotation schedule:**
```javascript
const lastRotation = new Date("2025-11-24"); // Deployment date
const nextRotation = new Date(lastRotation);
nextRotation.setDate(nextRotation.getDate() + 180); // 180 days

const daysUntilRotation = Math.floor((nextRotation - new Date()) / (1000 * 60 * 60 * 24));
console.log(`Days until key rotation: ${daysUntilRotation}`);

if (daysUntilRotation < 30) {
  console.log("⚠️  Key rotation required within 30 days");
  console.log("See: docs/KEY_ROTATION_PROCEDURE.md");
}
```

**If Hardware Wallet Not Yet Configured:**
- Order Ledger Nano or Trezor
- Schedule migration window
- Prepare migration scripts
- Test on testnet first
- Execute rotation per KEY_ROTATION_PROCEDURE.md

---

**2. Privacy Audit**

**Comprehensive privacy check:**

```javascript
// Test all public functions return only aggregates
const tests = [
  {
    name: "TreasuryPrivacy.getSolvencyAttestation",
    test: async () => {
      const attestation = await treasuryPrivacy.getSolvencyAttestation();
      return (
        typeof attestation.isSolvent === "boolean" &&
        typeof attestation.collateralRatio === "bigint" &&
        typeof attestation.lastUpdateBlock === "bigint" &&
        typeof attestation.attestationHash === "string"
      );
    }
  },
  {
    name: "CompliancePrivate.isCompliant (no PII)",
    test: async () => {
      const result = await compliancePrivate.isCompliant(TEST_ADDRESS);
      return typeof result === "boolean"; // Only boolean, no identity
    }
  },
  {
    name: "PrivateVaultProof.tokenURI (returns PRIVATE)",
    test: async () => {
      const uri = await privateVaultProof.tokenURI(1);
      return uri === "PRIVATE";
    }
  }
];

for (const test of tests) {
  try {
    const passed = await test.test();
    console.log(test.name, passed ? "✅ PASS" : "❌ FAIL");
  } catch (error) {
    console.log(test.name, "❌ FAIL:", error.message);
  }
}
```

**Expected:** All tests PASS ✅

---

**3. Generate Monthly Attestation**

```javascript
// Admin-only: Generate comprehensive monthly report
const monthlyReport = {
  period: "2025-11",
  solvencyStatus: await treasuryPrivacy.isSystemSolvent(),
  averageCollateralRatio: "128.45%", // Calculate from daily snapshots
  totalVaultProofs: (await privateVaultProof.getTotalProofs()).toString(),
  complianceRate: "98.5%", // Calculate from compliance checks
  privacyIncidents: 0,
  keyRotationsPerformed: 0,
  systemUptime: "99.97%"
};

// Publish hash to IPFS
const reportHash = ethers.keccak256(ethers.toUtf8Bytes(JSON.stringify(monthlyReport)));
console.log("Monthly Report Hash:", reportHash);

// Store encrypted report
fs.writeFileSync(
  `reports/monthly_${monthlyReport.period}.json.enc`,
  encrypt(JSON.stringify(monthlyReport))
);
```

---

## 🚨 EMERGENCY PROCEDURES

### Scenario 1: Solvency Alert (Collateral Ratio < 120%)

**Immediate Actions (Within 5 Minutes):**
```javascript
// 1. Verify alert is real (not oracle error)
const attestation = await treasuryPrivacy.getSolvencyAttestation();
console.log("Confirmed Ratio:", attestation.collateralRatio / 100);

// 2. Activate emergency mode (pauses all operations)
await treasuryPrivacy.emergencyPrivacyMode(true);

// 3. Halt UnyUSD minting
// (Handled by MonetaryPolicy.sol in Phase 2)

// 4. Alert emergency response team
sendAlert("SOLVENCY_BREACH", {
  ratio: attestation.collateralRatio / 100,
  timestamp: Date.now()
});
```

**Investigation (Within 30 Minutes):**
1. Review reserve snapshot (admin only)
2. Verify all oracle inputs
3. Check for liquidation events
4. Audit recent transactions
5. Calculate required reserve addition

**Resolution (Within 24 Hours):**
1. Add emergency reserves to meet 120% minimum
2. Liquidate undercollateralized positions
3. Verify ratio restored
4. Deactivate emergency mode
5. Publish incident report (hash only)

---

### Scenario 2: Privacy Breach (Address Exposed)

**Immediate Actions:**
```javascript
// 1. Confirm breach
// Example: Treasury address found in public explorer listing

// 2. Emergency privacy mode
await treasuryPrivacy.emergencyPrivacyMode(true);

// 3. Rotate exposed addresses
// (Requires admin key and coordination with treasury operations)

// 4. Update oracle monitors
// (Point to new addresses, Phase 2)

// 5. Investigate leak source
// - Check explorer configuration
// - Review recent code deployments
// - Audit access logs
// - Check for social engineering
```

**Mitigation:**
1. Deploy new treasury contract if necessary
2. Transfer reserves to new private addresses
3. Update privacy system with new addresses
4. Strengthen OPSEC procedures
5. Document incident and prevention measures

---

### Scenario 3: Admin Key Compromise

**Immediate Actions (Within 1 Minute):**
```javascript
// 1. EMERGENCY PAUSE (from emergency admin key)
await treasuryPrivacy.emergencyPrivacyMode(true);

// 2. Revoke compromised key (from emergency admin)
await treasuryPrivacy.revokeRole(PRIVACY_ADMIN_ROLE, compromisedAddress);
await compliancePrivate.revokeRole(COMPLIANCE_ADMIN_ROLE, compromisedAddress);
await privateVaultProof.revokeRole(METADATA_ADMIN_ROLE, compromisedAddress);

// 3. Grant roles to secure emergency key
await treasuryPrivacy.grantRole(PRIVACY_ADMIN_ROLE, emergencySecureAddress);
```

**Recovery (Within 24 Hours):**
1. Generate new cold wallet
2. Transfer admin roles to new wallet
3. Perform full security audit
4. Review all transactions from compromised key
5. Update all documentation with new addresses
6. Migrate to hardware wallet immediately

---

## 📞 CONTACTS

**Emergency Response Team:**
- Primary: [Encrypted contact method]
- Backup: [Secure communication channel]
- Emergency Multisig: [Multisig wallet address]

**Third-Party Auditors:**
- Security Audit: [Contact]
- Compliance Audit: [Contact]
- Financial Audit: [Contact]

**Infrastructure:**
- RPC Provider: http://3.226.97.70:8545
- Explorer: https://scan.unykorn.org
- IPFS Gateway: [Gateway URL]

---

## 📚 REFERENCE DOCUMENTS

- **Phase 1 Deployment:** `docs/PHASE1_DEPLOYMENT_GUIDE.md`
- **Key Rotation:** `docs/KEY_ROTATION_PROCEDURE.md`
- **Emergency Procedures:** `docs/EMERGENCY_RESPONSE.md`
- **Privacy Architecture:** `docs/SOVEREIGN_PRIVACY_ARCHITECTURE.md`
- **Contract Specifications:** `contracts/privacy/*.sol`

---

## 🔐 OPERATIONAL SECURITY CHECKLIST

### Daily
- [ ] Verify system solvency
- [ ] Check explorer privacy widget
- [ ] Review access logs
- [ ] Test privacy hardening

### Weekly
- [ ] Generate attestation report
- [ ] Review compliance proofs
- [ ] Audit vault proofs
- [ ] Backup encrypted reports

### Monthly
- [ ] Key rotation review
- [ ] Comprehensive privacy audit
- [ ] Generate monthly attestation
- [ ] Update documentation

### Quarterly
- [ ] Third-party security audit
- [ ] Compliance audit
- [ ] Financial audit
- [ ] Rotate oracle validator keys (Phase 2)

### Annually
- [ ] Rotate admin keys
- [ ] Comprehensive security review
- [ ] Update emergency procedures
- [ ] Review insurance coverage

---

🕶️ **Unykorn Privacy System - Operational Excellence**
