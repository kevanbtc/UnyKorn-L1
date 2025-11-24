# 🜁 PHASE 1 DEPLOYMENT GUIDE - UNYKORN PRIVACY SYSTEM

**Status:** READY FOR DEPLOYMENT  
**Timeline:** 1-2 hours  
**Difficulty:** Intermediate  
**Security Level:** 🕶️ BLACK-BOX NATION-STATE MODE

---

## 📋 PRE-DEPLOYMENT CHECKLIST

### ✅ Required Setup

- [ ] Node.js 18+ installed
- [ ] Hardhat development environment
- [ ] Access to Unykorn L1 RPC (http://3.226.97.70:8545)
- [ ] Old admin wallet available for funding
- [ ] Secure machine (ideally air-gapped for key generation)
- [ ] Encrypted USB for key backup (recommended)

### ✅ Security Preparation

- [ ] Close unnecessary applications
- [ ] Disable screen recording/sharing
- [ ] Prepare to clear terminal history
- [ ] Have password manager ready
- [ ] Backup storage prepared

---

## 🔐 STEP 1: GENERATE NEW COLD WALLET

**Purpose:** Create fresh admin key separate from treasury operations

```powershell
cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337\privacy-deployment
npm install
npm run generate-key
```

**Expected Output:**
```
🔐 GENERATING NEW COLD WALLET FOR PRIVACY SYSTEM
============================================================

✅ NEW COLD WALLET GENERATED
============================================================

📍 ADDRESS:
0x1234...5678

🔑 PRIVATE KEY (COPY TO .env IMMEDIATELY):
0xabcd...ef01
```

**Actions:**
1. ✍️ Copy address to notepad
2. ✍️ Copy private key to .env file
3. ✍️ Copy private key to encrypted USB backup
4. 🗑️ Clear terminal history
5. 🔒 Close terminal

**Critical Security:**
- Private key should NEVER leave this machine except for encrypted backup
- NEVER paste private key in Discord/Telegram/Slack
- NEVER commit .env file to git
- NEVER screenshot private key

---

## 💰 STEP 2: FUND NEW COLD WALLET

**Purpose:** Provide ETH for contract deployment gas

**From your old admin wallet** (`0xaD17ce9a6BAb5c78410bF7597e0eDd017abF67b8`):

```javascript
// Using Metamask or web3:
// Send to: <YOUR_NEW_COLD_WALLET_ADDRESS>
// Amount: 10 ETH
// Gas: 21000 wei

// Or via RPC:
const tx = {
  to: "0x<YOUR_NEW_COLD_WALLET_ADDRESS>",
  value: ethers.parseEther("10"),
};
await oldAdminWallet.sendTransaction(tx);
```

**Verification:**
```powershell
# Check balance
curl -X POST http://3.226.97.70:8545 -H "Content-Type: application/json" -d '{
  "jsonrpc":"2.0",
  "method":"eth_getBalance",
  "params":["0x<YOUR_NEW_COLD_WALLET_ADDRESS>", "latest"],
  "id":1
}'
```

Expected: `"result": "0x8ac7230489e80000"` (10 ETH in hex)

---

## 🛠️ STEP 3: CONFIGURE ENVIRONMENT

**Create .env file:**

```powershell
cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337\privacy-deployment
Copy-Item .env.example .env
notepad .env
```

**Fill in .env:**
```bash
RPC_URL=http://3.226.97.70:8545
CHAIN_ID=1337
PRIVACY_ADMIN_KEY=0x<YOUR_NEW_COLD_WALLET_PRIVATE_KEY>
GAS_PRICE=1000000000
GAS_LIMIT=8000000
EXPLORER_URL=https://scan.unykorn.org
```

**Verify .env is in .gitignore:**
```powershell
Get-Content ..\.gitignore | Select-String ".env"
```

Expected: `.env` should be listed

---

## 🚀 STEP 4: DEPLOY PRIVACY CONTRACTS

**Run deployment:**

```powershell
cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337\privacy-deployment
npm run deploy
```

**Expected Output:**
```
🜁 UNYKORN PRIVACY SYSTEM - PHASE 1 DEPLOYMENT
============================================================

📍 Deployer: 0x1234...5678
💰 Balance: 10.0 ETH
⛓️  Network: unykorn
🔗 Chain ID: 1337

⏳ Starting deployment...

📦 Deploying TreasuryPrivacy...
✅ TreasuryPrivacy: 0xABCD...1234

📦 Deploying CompliancePrivate...
✅ CompliancePrivate: 0xEF01...5678

📦 Deploying PrivateVaultProof...
✅ PrivateVaultProof: 0x9876...ABCD

💾 Deployment addresses saved to: privacy_addresses.json

✅ PHASE 1 DEPLOYMENT COMPLETE
```

**If deployment fails:**
- Check RPC connection: `curl http://3.226.97.70:8545`
- Check gas price: Increase if network congested
- Check balance: Ensure 10 ETH available
- Check .env: Verify PRIVACY_ADMIN_KEY is correct

---

## ⚙️ STEP 5: CONFIGURE ROLES

**Grant roles and set permissions:**

```powershell
npm run configure
```

**Expected Output:**
```
🔧 CONFIGURING PRIVACY SYSTEM ROLES
============================================================

📍 Admin: 0x1234...5678
⛓️  Network: unykorn

⏳ Configuring roles...

🔐 Configuring TreasuryPrivacy oracle role...
   → Oracle role ready for Phase 2 validators

🔐 Configuring CompliancePrivate roles...
   → Admin has COMPLIANCE_OFFICER_ROLE

🔐 Configuring PrivateVaultProof roles...
   → Admin has VAULT_MANAGER_ROLE

🔒 Setting default privacy levels...
   → All components set to CONFIDENTIAL by default

💾 Configuration saved to: privacy_config.json

✅ CONFIGURATION COMPLETE
```

---

## 🔍 STEP 6: VERIFY DEPLOYMENT

**Test privacy hardening:**

```javascript
// Connect to TreasuryPrivacy
const treasuryPrivacy = await ethers.getContractAt(
  "TreasuryPrivacy",
  "<TREASURY_PRIVACY_ADDRESS>"
);

// Test public functions (should return aggregate only)
const attestation = await treasuryPrivacy.getSolvencyAttestation();
console.log("Solvency:", attestation.isSolvent);
console.log("Collateral Ratio:", attestation.collateralRatio.toString());

// This should work:
const isSolvent = await treasuryPrivacy.isSystemSolvent();
console.log("System Solvent:", isSolvent);

// This should FAIL if not admin:
try {
  const snapshot = await treasuryPrivacy.getReserveSnapshot();
  console.log("❌ ERROR: Private function exposed!");
} catch (error) {
  console.log("✅ Privacy protected: Admin-only function secured");
}
```

**Expected Result:**
- Public functions return aggregate data ✅
- Private functions revert with "AccessControl" error ✅
- No vault addresses exposed ✅
- No transaction history visible ✅

---

## 📊 STEP 7: UPDATE EXPLORER

**Update scan.unykorn.org configuration:**

1. **Add privacy addresses to explorer config:**

```json
{
  "privacyContracts": {
    "TreasuryPrivacy": "0xABCD...1234",
    "CompliancePrivate": "0xEF01...5678",
    "PrivateVaultProof": "0x9876...ABCD"
  },
  "displayMode": "AGGREGATE_ONLY",
  "hideVaultDetails": true,
  "hideTransactionOrigins": true
}
```

2. **Add privacy widget to homepage:**

```javascript
// Query TreasuryPrivacy for solvency status
const attestation = await treasuryPrivacy.getSolvencyAttestation();

// Display on explorer:
<div className="privacy-widget">
  <h3>Sovereign Reserve Status</h3>
  <div className="status">
    {attestation.isSolvent ? "🟢 SOLVENT" : "🔴 INSOLVENT"}
  </div>
  <div className="ratio">
    Collateral Ratio: {(attestation.collateralRatio / 100).toFixed(2)}%
  </div>
  <div className="updated">
    Last Update: Block #{attestation.lastUpdateBlock}
  </div>
  <div className="details">
    Reserve Details: <strong>CONFIDENTIAL</strong>
  </div>
</div>
```

3. **Hide treasury contracts from public listings:**
- Remove UnykornTreasury from indexed contracts
- Remove TreasuryReporter from indexed contracts
- Mark as "SYSTEM CONTRACT - CONFIDENTIAL"

---

## 🔄 STEP 8: KEY ROTATION PLANNING

**Migrate to hardware wallet (recommended after Phase 1):**

### Option A: Ledger Nano
```
1. Install Ledger Live
2. Install Ethereum app on Ledger
3. Connect Ledger to computer
4. In Ledger Live: Settings → Advanced → Ethereum
5. Enable "Blind signing" for contract interactions
6. Get Ledger address: Accounts → Ethereum → Account 1
7. Grant admin roles to Ledger address
8. Revoke roles from cold wallet
9. Transfer remaining ETH to Ledger or back to treasury
```

### Option B: Trezor
```
1. Install Trezor Suite
2. Connect Trezor to computer
3. Get Ethereum address from Suite
4. Grant admin roles to Trezor address
5. Revoke roles from cold wallet
6. Transfer remaining ETH to Trezor or back to treasury
```

### Key Rotation Script
```javascript
// Grant roles to hardware wallet
await treasuryPrivacy.grantRole(PRIVACY_ADMIN_ROLE, hardwareWalletAddress);
await compliancePrivate.grantRole(COMPLIANCE_ADMIN_ROLE, hardwareWalletAddress);
await privateVaultProof.grantRole(METADATA_ADMIN_ROLE, hardwareWalletAddress);

// Revoke roles from cold wallet (after 24 hour timelock)
await treasuryPrivacy.revokeRole(PRIVACY_ADMIN_ROLE, coldWalletAddress);
await compliancePrivate.revokeRole(COMPLIANCE_ADMIN_ROLE, coldWalletAddress);
await privateVaultProof.revokeRole(METADATA_ADMIN_ROLE, coldWalletAddress);
```

---

## 📝 STEP 9: DOCUMENTATION

**Update deployed_addresses.json:**

```json
{
  "privacy": {
    "TreasuryPrivacy": "0xABCD...1234",
    "CompliancePrivate": "0xEF01...5678",
    "PrivateVaultProof": "0x9876...ABCD",
    "privacyAdmin": "0x1234...5678",
    "deploymentDate": "2025-11-24T12:00:00Z",
    "phase": 1,
    "nextPhase": "Oracle deployment (Phase 2)"
  }
}
```

**Update EXPLORERS.md:**

Add section:
```markdown
## Phase 4.5: Privacy System (LIVE)

**Status:** ✅ OPERATIONAL

### TreasuryPrivacy
- **Address:** 0xABCD...1234
- **Purpose:** Sovereign privacy layer - hides vault details
- **Public Functions:**
  - `getSolvencyAttestation()` - Returns aggregate solvency status
  - `isSystemSolvent()` - Boolean solvency check
  - `getCollateralRatio()` - Current collateralization percentage

### CompliancePrivate
- **Address:** 0xEF01...5678
- **Purpose:** Zero-knowledge compliance verification
- **Public Functions:**
  - `isCompliant(address)` - Boolean compliance check (no PII)
  - `verifyComplianceProof(bytes32)` - Verify compliance hash

### PrivateVaultProof
- **Address:** 0x9876...ABCD
- **Purpose:** Privacy-enhanced vault proof NFTs
- **Public Functions:**
  - `isVaultProofActive(uint256)` - Check proof validity
  - `verifyAssetHash(uint256, bytes32)` - Zero-knowledge asset verification
```

---

## ✅ POST-DEPLOYMENT CHECKLIST

- [ ] All contracts deployed successfully
- [ ] Roles configured correctly
- [ ] Privacy hardening verified (public functions return aggregates only)
- [ ] Explorer updated with privacy widget
- [ ] Treasury contracts hidden from explorer listings
- [ ] Cold wallet private key backed up to encrypted USB
- [ ] .env file secured (not in git)
- [ ] Documentation updated
- [ ] Team notified of privacy deployment
- [ ] Hardware wallet migration planned

---

## 🚨 EMERGENCY PROCEDURES

### If Private Key Compromised

```javascript
// Immediately activate emergency privacy mode
await treasuryPrivacy.emergencyPrivacyMode(true);

// Revoke all roles from compromised key
await treasuryPrivacy.revokeRole(PRIVACY_ADMIN_ROLE, compromisedAddress);
await compliancePrivate.revokeRole(COMPLIANCE_ADMIN_ROLE, compromisedAddress);

// Grant roles to new emergency key
await treasuryPrivacy.grantRole(EMERGENCY_ROLE, newSecureAddress);

// Pause all oracle updates
// ... (Phase 2)

// Forensic analysis and key rotation
```

### If Deployment Fails Mid-Process

1. **DO NOT** panic-redeploy
2. Check which contracts succeeded
3. Verify contract addresses
4. Resume from failed step
5. Document incident

---

## 📈 PHASE 2 PREVIEW

**Next Steps (Weeks 2-6):**
1. Deploy UnykornReserveOracle.sol
2. Set up 4 validator nodes
3. Configure XRPL reserve monitoring
4. Integrate oracle with TreasuryPrivacy
5. Test multi-validator attestation
6. Launch combined ETH + XRPL solvency proofs

**Phase 2 Guide:** `docs/PHASE2_ORACLE_DEPLOYMENT.md` (coming soon)

---

## 🔐 SECURITY SUMMARY

**What's Now Private:**
- ✅ All vault addresses
- ✅ All reserve balances
- ✅ All transaction origins
- ✅ All compliance identities
- ✅ All asset backing details

**What's Now Public:**
- ✅ System solvency status (boolean)
- ✅ Collateralization ratio (percentage)
- ✅ Last oracle update (block number)
- ✅ Cryptographic attestation (hash)

**Result:** 🕶️ **BLACK-BOX NATION-STATE MODE ACTIVATED**

---

**Questions?** Check `docs/PRIVACY_OPERATIONS.md` or `docs/KEY_ROTATION_PROCEDURE.md`

**Emergency Contact:** [Your secure communication channel]

🜁 **Unykorn Privacy System - Phase 1 Complete**
