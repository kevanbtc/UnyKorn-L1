# 🔄 KEY ROTATION PROCEDURE

**Document:** Privacy System Key Rotation  
**Version:** 1.0  
**Security Level:** 🔴 CRITICAL  
**Last Updated:** November 24, 2025

---

## 📅 ROTATION SCHEDULE

| Key Type | Rotation Frequency | Last Rotation | Next Rotation |
|----------|-------------------|---------------|---------------|
| Privacy Admin | 180 days | 2025-11-24 | 2026-05-23 |
| Oracle Validators | 90 days | TBD (Phase 2) | TBD |
| Emergency Admin | 365 days | 2025-11-24 | 2026-11-24 |
| Compliance Officer | 180 days | 2025-11-24 | 2026-05-23 |

**Triggers for Emergency Rotation:**
- ❌ Key compromise suspected or confirmed
- ❌ Unauthorized access detected
- ❌ Employee departure (had key access)
- ❌ Lost/stolen hardware wallet
- ❌ Security audit recommendation

---

## 🛡️ PRE-ROTATION CHECKLIST

### 30 Days Before Rotation

- [ ] Schedule rotation window (low-traffic period)
- [ ] Notify emergency response team
- [ ] Prepare backup admin keys (2-3 trusted parties)
- [ ] Test rotation procedure on testnet
- [ ] Backup current state (addresses, configurations)
- [ ] Review access control lists
- [ ] Document current key holders

### 7 Days Before Rotation

- [ ] Confirm rotation window
- [ ] Prepare new hardware wallet (if migrating)
- [ ] Generate new cold wallet keys
- [ ] Test new keys on testnet
- [ ] Prepare rollback plan
- [ ] Brief all key holders
- [ ] Set up monitoring alerts

### 24 Hours Before Rotation

- [ ] Final backup of all configurations
- [ ] Verify RPC connection stable
- [ ] Check gas prices (ensure sufficient for transactions)
- [ ] Prepare encrypted communication channels
- [ ] Test emergency procedures
- [ ] Confirm all team members available
- [ ] Prepare incident response plan

---

## 🔐 ROTATION PROCEDURES

### Procedure 1: Cold Wallet → Hardware Wallet Migration (RECOMMENDED)

**Purpose:** Migrate from temporary cold wallet to Ledger/Trezor  
**Timeline:** 2-4 hours  
**Risk Level:** LOW (no service interruption)

#### Step 1: Prepare Hardware Wallet

**For Ledger Nano:**
```
1. Unbox Ledger Nano (X or S Plus recommended)
2. Initialize device with PIN
3. Write down 24-word recovery phrase
4. Store recovery phrase in fireproof safe (offsite backup)
5. Install Ledger Live on secure computer
6. Install Ethereum app on Ledger
7. Enable "Blind signing" (for contract interactions)
   → Settings → Ethereum → Blind signing → ON
8. Verify firmware is latest version
```

**For Trezor:**
```
1. Unbox Trezor (Model T recommended)
2. Initialize device with PIN
3. Write down 12/24-word recovery phrase
4. Store recovery phrase in fireproof safe (offsite backup)
5. Install Trezor Suite
6. Update firmware to latest version
7. Enable Ethereum support
```

#### Step 2: Get Hardware Wallet Address

**Ledger:**
```javascript
// Using ethers + Ledger
import { LedgerSigner } from "@ethersproject/hardware-wallets";

const ledgerSigner = new LedgerSigner(provider, "hid", "m/44'/60'/0'/0/0");
const ledgerAddress = await ledgerSigner.getAddress();
console.log("Ledger Address:", ledgerAddress);
```

**Trezor:**
```javascript
// Using ethers + Trezor
import TrezorConnect from "trezor-connect";

await TrezorConnect.init({ manifest: { email: "...", appUrl: "..." } });
const result = await TrezorConnect.ethereumGetAddress({ path: "m/44'/60'/0'/0/0" });
const trezorAddress = result.payload.address;
console.log("Trezor Address:", trezorAddress);
```

#### Step 3: Fund Hardware Wallet

```javascript
// From cold wallet, send gas for operations
const tx = {
  to: hardwareWalletAddress,
  value: ethers.parseEther("0.5") // 0.5 ETH for gas
};

const receipt = await coldWallet.sendTransaction(tx);
await receipt.wait();
console.log("Hardware wallet funded:", receipt.hash);
```

#### Step 4: Grant Roles to Hardware Wallet

**Connect hardware wallet to computer and run:**

```javascript
// Using hardware wallet signer
const treasuryPrivacy = await ethers.getContractAt(
  "TreasuryPrivacy",
  TREASURY_PRIVACY_ADDRESS,
  coldWalletSigner // Still using cold wallet
);

// Grant all roles to hardware wallet
console.log("Granting PRIVACY_ADMIN_ROLE...");
let tx = await treasuryPrivacy.grantRole(PRIVACY_ADMIN_ROLE, hardwareWalletAddress);
await tx.wait();

console.log("Granting EMERGENCY_ROLE...");
tx = await treasuryPrivacy.grantRole(EMERGENCY_ROLE, hardwareWalletAddress);
await tx.wait();

// Repeat for other contracts
const compliancePrivate = await ethers.getContractAt(
  "CompliancePrivate",
  COMPLIANCE_PRIVATE_ADDRESS,
  coldWalletSigner
);

console.log("Granting COMPLIANCE_ADMIN_ROLE...");
tx = await compliancePrivate.grantRole(COMPLIANCE_ADMIN_ROLE, hardwareWalletAddress);
await tx.wait();

const privateVaultProof = await ethers.getContractAt(
  "PrivateVaultProof",
  PRIVATE_VAULT_PROOF_ADDRESS,
  coldWalletSigner
);

console.log("Granting METADATA_ADMIN_ROLE...");
tx = await privateVaultProof.grantRole(METADATA_ADMIN_ROLE, hardwareWalletAddress);
await tx.wait();

console.log("✅ All roles granted to hardware wallet");
```

#### Step 5: Verify Hardware Wallet Access

**Test with hardware wallet signer:**

```javascript
// Switch to hardware wallet signer
const treasuryPrivacyHW = await ethers.getContractAt(
  "TreasuryPrivacy",
  TREASURY_PRIVACY_ADDRESS,
  hardwareWalletSigner // Using hardware wallet now
);

// Test admin-only function
try {
  const snapshot = await treasuryPrivacyHW.getReserveSnapshot();
  console.log("✅ Hardware wallet has admin access");
} catch (error) {
  console.log("❌ ERROR: Hardware wallet missing permissions");
  console.log("DO NOT PROCEED - Rollback required");
  process.exit(1);
}
```

#### Step 6: Revoke Cold Wallet Roles (After 24 Hour Delay)

**⚠️ CRITICAL: Wait 24 hours to ensure hardware wallet works correctly**

```javascript
// After 24 hour verification period, revoke cold wallet
const treasuryPrivacyHW = await ethers.getContractAt(
  "TreasuryPrivacy",
  TREASURY_PRIVACY_ADDRESS,
  hardwareWalletSigner
);

console.log("Revoking cold wallet roles...");

let tx = await treasuryPrivacyHW.revokeRole(PRIVACY_ADMIN_ROLE, coldWalletAddress);
await tx.wait();

tx = await treasuryPrivacyHW.revokeRole(EMERGENCY_ROLE, coldWalletAddress);
await tx.wait();

// Repeat for other contracts
// ...

console.log("✅ Cold wallet roles revoked");
console.log("⚠️  Transfer remaining ETH from cold wallet to treasury or burn");
```

#### Step 7: Secure Cold Wallet Retirement

```javascript
// Transfer remaining ETH to treasury or secure storage
const remainingBalance = await provider.getBalance(coldWalletAddress);
console.log("Cold wallet remaining balance:", ethers.formatEther(remainingBalance));

if (remainingBalance > 0n) {
  const tx = await coldWallet.sendTransaction({
    to: TREASURY_ADDRESS, // Or secure storage address
    value: remainingBalance - ethers.parseEther("0.001") // Leave dust for gas
  });
  await tx.wait();
  console.log("✅ Remaining ETH transferred");
}

// SECURELY DELETE cold wallet private key
// 1. Remove from .env file
// 2. Overwrite file with random data (use shred/srm tool)
// 3. Clear terminal history
// 4. Clear clipboard
// 5. Restart computer
console.log("⚠️  MANUALLY DELETE cold wallet private key from all locations");
```

---

### Procedure 2: Emergency Key Rotation (Compromise Detected)

**Purpose:** Immediate key rotation due to security incident  
**Timeline:** 1 hour  
**Risk Level:** HIGH (requires immediate action)

#### Immediate Actions (Within 5 Minutes)

```javascript
// 1. Activate emergency privacy mode (from emergency admin)
await treasuryPrivacy.emergencyPrivacyMode(true);

// 2. Revoke compromised key IMMEDIATELY
await treasuryPrivacy.revokeRole(PRIVACY_ADMIN_ROLE, compromisedAddress);
await compliancePrivate.revokeRole(COMPLIANCE_ADMIN_ROLE, compromisedAddress);
await privateVaultProof.revokeRole(METADATA_ADMIN_ROLE, compromisedAddress);

console.log("✅ Compromised key revoked");
```

#### Generate Emergency Replacement Key (Within 15 Minutes)

```javascript
// Generate new key on air-gapped machine
const emergencyWallet = ethers.Wallet.createRandom();
console.log("Emergency Address:", emergencyWallet.address);
console.log("Emergency Private Key:", emergencyWallet.privateKey);

// IMMEDIATELY save to encrypted USB
// DO NOT store on networked computer

// Fund emergency wallet
// (From emergency multisig or backup admin)
```

#### Grant Emergency Roles (Within 30 Minutes)

```javascript
// Using emergency admin or multisig
await treasuryPrivacy.grantRole(PRIVACY_ADMIN_ROLE, emergencyWallet.address);
await treasuryPrivacy.grantRole(EMERGENCY_ROLE, emergencyWallet.address);
// ... (other contracts)

console.log("✅ Emergency key activated");
```

#### Post-Incident Actions (Within 24 Hours)

1. **Forensic Analysis:**
   - Review all transactions from compromised key
   - Check for unauthorized access
   - Identify breach vector
   - Document incident timeline

2. **Security Audit:**
   - Full system security review
   - Check for backdoors or persistence mechanisms
   - Verify all other keys are secure
   - Update security procedures

3. **Migration to Hardware Wallet:**
   - Order new hardware wallet
   - Follow Procedure 1 to migrate from emergency wallet
   - Never reuse compromised key

4. **Incident Report:**
   - Document breach details (encrypted)
   - Publish hash of incident report to IPFS
   - Notify stakeholders (as required)
   - Update security documentation

---

### Procedure 3: Scheduled Oracle Validator Rotation (Phase 2)

**Purpose:** Rotate oracle validator keys every 90 days  
**Timeline:** 4 hours  
**Risk Level:** LOW (no service interruption if done correctly)

**Will be detailed in Phase 2 documentation**

---

## 🔍 VERIFICATION PROCEDURES

### After Every Key Rotation

**1. Verify New Key Has Access:**
```javascript
// Test each contract
const contracts = [
  { name: "TreasuryPrivacy", address: TREASURY_PRIVACY_ADDRESS },
  { name: "CompliancePrivate", address: COMPLIANCE_PRIVATE_ADDRESS },
  { name: "PrivateVaultProof", address: PRIVATE_VAULT_PROOF_ADDRESS }
];

for (const contract of contracts) {
  const instance = await ethers.getContractAt(
    contract.name,
    contract.address,
    newKeySigner
  );
  
  try {
    // Test admin function
    const hasRole = await instance.hasRole(ADMIN_ROLE, newKeyAddress);
    console.log(`${contract.name}: ${hasRole ? "✅ PASS" : "❌ FAIL"}`);
  } catch (error) {
    console.log(`${contract.name}: ❌ FAIL - ${error.message}`);
  }
}
```

**2. Verify Old Key Revoked:**
```javascript
for (const contract of contracts) {
  const instance = await ethers.getContractAt(contract.name, contract.address);
  const hasRole = await instance.hasRole(ADMIN_ROLE, oldKeyAddress);
  
  if (hasRole) {
    console.log(`❌ ERROR: Old key still has access to ${contract.name}`);
  } else {
    console.log(`✅ Old key revoked from ${contract.name}`);
  }
}
```

**3. Verify System Still Operational:**
```javascript
// Test privacy system functions
const attestation = await treasuryPrivacy.getSolvencyAttestation();
console.log("Solvency:", attestation.isSolvent);
console.log("System operational:", attestation.isSolvent ? "✅" : "❌");

// Test explorer integration
// Visit https://scan.unykorn.org
// Verify privacy widget displays correctly
```

---

## 📝 DOCUMENTATION UPDATES

### After Key Rotation

**1. Update .env file:**
```bash
# OLD (REVOKED):
# PRIVACY_ADMIN_KEY=0xOLD_KEY...

# NEW (ACTIVE):
PRIVACY_ADMIN_KEY=0xNEW_KEY...

# Update timestamp
# Last Key Rotation: 2025-11-24
```

**2. Update privacy_config.json:**
```json
{
  "adminAddress": "0xNEW_ADDRESS...",
  "lastKeyRotation": "2025-11-24T12:00:00Z",
  "nextKeyRotation": "2026-05-23T12:00:00Z",
  "rotationType": "hardware_wallet_migration",
  "hardwareWallet": "Ledger Nano X"
}
```

**3. Update KEY_ROTATION_PROCEDURE.md:**
```markdown
## Rotation History

| Date | Type | Old Key | New Key | Reason |
|------|------|---------|---------|--------|
| 2025-11-24 | Cold → Hardware | 0xOLD... | 0xNEW... | Initial migration |
```

---

## 🚨 ROLLBACK PROCEDURE

**If Key Rotation Fails:**

```javascript
// 1. DO NOT revoke old key yet
console.log("⚠️  Keeping old key active for rollback");

// 2. Investigate failure
// - Check hardware wallet connection
// - Verify transaction signatures
// - Test contract access

// 3. If unrecoverable, rollback:
// - Revoke new key roles
await treasuryPrivacy.revokeRole(PRIVACY_ADMIN_ROLE, newKeyAddress);

// - Keep using old key
console.log("✅ Rolled back to old key");

// - Schedule retry with different hardware wallet/method
```

---

## 📞 EMERGENCY CONTACTS

**Key Rotation Support:**
- Primary: [Encrypted contact]
- Hardware Wallet Support: Ledger/Trezor official support
- Emergency Multisig: [Multisig address]

**Incident Response:**
- Security Team: [Contact]
- Legal: [Contact]
- Third-Party Auditor: [Contact]

---

## ✅ POST-ROTATION CHECKLIST

- [ ] New key has all required roles
- [ ] Old key roles revoked (after 24 hour delay)
- [ ] System operational verification complete
- [ ] Documentation updated (.env, config.json, this doc)
- [ ] Recovery phrase secured (fireproof safe, offsite backup)
- [ ] Old key securely deleted
- [ ] Team notified of rotation completion
- [ ] Monitoring alerts configured for new key
- [ ] Rotation logged in audit trail
- [ ] Next rotation scheduled in calendar

---

🔐 **Key rotation is your first line of defense. Never skip scheduled rotations.**

🕶️ **Unykorn Privacy System - Key Management Excellence**
