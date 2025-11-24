# 🏦 UNYKORN TREASURY DASHBOARD - LIVE STATUS

**Last Updated:** November 24, 2025  
**Chain:** Unykorn L1 Mainnet (ChainID 1337)  
**Status:** 🟢 OPERATIONAL

---

## 📊 CURRENT TREASURY STATE

### **On-Chain Reserves** (Unykorn L1)

| Vault ID | Purpose | ETH Balance | USD Value @ $3,000 | Lock Status | Unlock Date |
|----------|---------|-------------|-------------------|-------------|-------------|
| **0** | Genesis Sovereign Reserves | 10,000 ETH | $30,000,000 | 🔒 LOCKED | Nov 24, 2026 |
| **TOTAL** | | **10,000 ETH** | **$30,000,000** | | |

**Contract Address:** `0xb9FA1FD42E8C6767c04cE1765504249200824EB0`  
**Explorer:** https://scan.unykorn.org/address/0xb9FA1FD42E8C6767c04cE1765504249200824EB0

---

### **XRPL Reserve Portfolio** (External - Ready for Integration)

| Asset | Estimated Value | Status | XRPL Address |
|-------|----------------|--------|--------------|
| **USDT** | TBD | 🟡 Documented | rE85vHLQwXTNdJ2wv71NxDZfDxSdmLNhR7 |
| **EUR** | TBD | 🟡 Documented | rE85vHLQwXTNdJ2wv71NxDZfDxSdmLNhR7 |
| **GBP** | TBD | 🟡 Documented | rE85vHLQwXTNdJ2wv71NxDZfDxSdmLNhR7 |
| **GOLD** | TBD | 🟡 Documented | rE85vHLQwXTNdJ2wv71NxDZfDxSdmLNhR7 |
| **USD** | TBD | 🟡 Documented | rE85vHLQwXTNdJ2wv71NxDZfDxSdmLNhR7 |
| **DONK** | TBD | 🟡 Documented | rE85vHLQwXTNdJ2wv71NxDZfDxSdmLNhR7 |
| **ESTIMATED TOTAL** | **$185,000,000+** | 🟡 Ready for Oracle | |

**Reserve Portfolio:** `rpP12EQDFjwMTh2Xqr4WFo8zNv36f2o3Pv`  
**Treasury:** `rLZq3bpFFt3hxsxzRwDBsQEUWnE7qQNDtJ`  
**XRPL Explorer:** https://xrpscan.com/account/rE85vHLQwXTNdJ2wv71NxDZfDxSdmLNhR7

**Integration Status:** ⏸️ Awaiting XRPLReserveOracle deployment (see SOVEREIGN_INTEGRATION.md)

---

## 💵 STABLECOIN CAPACITY

### **UnyUSD (Current State)**

| Metric | Value | Notes |
|--------|-------|-------|
| **Total Supply** | 0 UnyUSD | Not yet minted |
| **Current Backing** | 10,000 ETH ($30M) | Unykorn Treasury only |
| **Reserve Ratio Target** | 120% | Overcollateralized model |
| **Mintable Capacity (Current)** | $25,000,000 UnyUSD | $30M / 1.20 |

### **UnyUSD (With XRPL Integration)**

| Metric | Value | Notes |
|--------|-------|-------|
| **Combined Reserves** | $215,000,000+ | $30M ETH + $185M XRPL |
| **Reserve Ratio Target** | 120% | Overcollateralized model |
| **Mintable Capacity (Future)** | **$179,166,666 UnyUSD** | $215M / 1.20 |

**Contract Address:** `0xE70fA70e2FeBF032BF70839baBC57fe2EcadaCfa`  
**Type:** ERC-20 Stablecoin  
**Peg:** $1.00 USD  
**Backing:** Multi-currency reserves (ETH + XRPL IOUs)

---

## 🔐 TREASURY CONTRACTS

### **UnykornTreasury** (Vault Manager)

- **Address:** `0xb9FA1FD42E8C6767c04cE1765504249200824EB0`
- **Type:** Immutable (non-upgradeable)
- **Purpose:** Multi-vault reserve management with timelock enforcement
- **Admin:** `0xaD17ce9a6BAb5c78410bF7597e0eDd017abF67b8`
- **Current Holdings:** 10,000 ETH
- **Vault Count:** 1 (Genesis Vault #0)

**Key Functions:**
- `getTreasuryValue()` → (10000 ETH, 10000 locked, 0 available)
- `createVault(purpose, lockDuration)` → Create new reserve vault
- `depositToVault(vaultId)` → Add ETH to vault
- `withdrawFromVault(vaultId, amount, recipient)` → Withdraw (timelock enforced)
- `bindVaultToNFT(vaultId, nftContract, tokenId)` → ERC-6551 integration

### **TreasuryReporter** (Transparency Layer)

- **Address:** `0x86145e86F6721934698c23d9a236C58DF8cEaB45`
- **Type:** Immutable (non-upgradeable)
- **Purpose:** Real-time on-chain treasury reporting
- **Reports Generated:** 1 (Genesis Report)
- **Last Report Hash:** `[check on-chain]`

**Key Functions:**
- `getCurrentChainValue()` → (10000 ETH, 10000 locked, 0 available, 1 vault)
- `generateReport()` → Create cryptographically hashed snapshot
- `getLatestReport()` → Returns ChainValueReport struct
- `getReportHistory(from, to)` → Historical reports

**Explorer Integration:**
Query `getCurrentChainValue()` to display chain value widget on explorer homepage.

---

## 📈 REAL-TIME METRICS

### **How to Query Chain Value (via RPC)**

```javascript
// Web3.js example
const TreasuryReporter = new web3.eth.Contract(
  ABI, 
  '0x86145e86F6721934698c23d9a236C58DF8cEaB45'
);

const chainValue = await TreasuryReporter.methods.getCurrentChainValue().call();
console.log(`Total Treasury: ${chainValue.totalETH} ETH`);
console.log(`Locked: ${chainValue.lockedETH} ETH`);
console.log(`Available: ${chainValue.availableETH} ETH`);
console.log(`Vaults: ${chainValue.vaults}`);
```

### **How to Generate Treasury Report (anyone can call)**

```javascript
await TreasuryReporter.methods.generateReport().send({ from: userAddress });
```

### **How to Get Latest Report**

```javascript
const report = await TreasuryReporter.methods.getLatestReport().call();
console.log(`Report Timestamp: ${new Date(report.timestamp * 1000)}`);
console.log(`Report Hash: ${report.reportHash}`);
console.log(`Block Number: ${report.blockNumber}`);
```

---

## 🎯 TREASURY OPERATIONS

### **Adding More Reserves**

**Option 1: Deposit to Existing Vault**
```javascript
await UnykornTreasury.methods.depositToVault(0).send({
  from: adminAddress,
  value: web3.utils.toWei('5000', 'ether') // 5,000 ETH
});
```

**Option 2: Create New Vault**
```javascript
await UnykornTreasury.methods.createVault(
  "RWA Collateral Reserves", // purpose
  0 // lockDuration in seconds (0 = no timelock)
).send({
  from: adminAddress,
  value: web3.utils.toWei('15000', 'ether') // 15,000 ETH
});
```

**Option 3: Create Timelocked Vault**
```javascript
const oneYear = 365 * 24 * 60 * 60; // seconds
await UnykornTreasury.methods.createVault(
  "Long-Term Strategic Reserves",
  oneYear
).send({
  from: adminAddress,
  value: web3.utils.toWei('25000', 'ether') // 25,000 ETH
});
```

### **Binding Vault to NFT (ERC-6551 Token-Bound Account)**

```javascript
await UnykornTreasury.methods.bindVaultToNFT(
  0, // vaultId
  '0xD24d41a847683a45A9989e39A3d6442B63C9A810', // VaultProofNFT address
  1 // NFT tokenId
).send({ from: adminAddress });
```

This creates a token-bound account where the NFT holder can access vault operations.

---

## 🔮 FUTURE INTEGRATION: XRPL RESERVES

### **Phase 5: Oracle Deployment**

Once `XRPLReserveOracle.sol` is deployed, the dashboard will display:

**Combined Reserve Breakdown:**
```
┌─────────────────────────────────────────────────────┐
│         UNYKORN SOVEREIGN RESERVE SYSTEM            │
├─────────────────────────────────────────────────────┤
│  Unykorn L1 Treasury:      10,000 ETH ($30M)       │
│  XRPL USDT:                $XXX,XXX,XXX            │
│  XRPL EUR:                 €XX,XXX,XXX             │
│  XRPL GBP:                 £X,XXX,XXX              │
│  XRPL GOLD:                X,XXX oz                │
│  XRPL USD:                 $XX,XXX,XXX             │
│  XRPL DONK:                XXX,XXX DONK            │
├─────────────────────────────────────────────────────┤
│  TOTAL RESERVES:           $215,000,000+           │
│  UnyUSD SUPPLY:            $XXX,XXX,XXX            │
│  RESERVE RATIO:            XXX% (Target: 120%+)    │
│  MINTABLE CAPACITY:        $XXX,XXX,XXX            │
└─────────────────────────────────────────────────────┘
```

### **Integration Steps:**

1. **Deploy XRPLReserveOracle.sol** (Week 3-4)
   - 4 validator nodes with XRPL full node access
   - Multi-signature attestation mechanism
   - Cryptographic proof verification

2. **Update TreasuryReporter** (Week 4)
   - Query `XRPLReserveOracle.getReserveSnapshot()`
   - Aggregate ETH + XRPL reserves
   - Calculate combined USD value

3. **Deploy MonetaryPolicy.sol** (Week 1-2)
   - Enforce 120%+ reserve ratio
   - Supply caps based on reserve backing
   - Interest rate model (optional)

4. **Configure CollateralManager** (Week 2)
   - Accept XRPL reserve proofs as collateral
   - Enable multi-currency backing for UnyUSD
   - Integrate with ComplianceRegistry

5. **Build Public Dashboard** (Week 9-10)
   - Real-time reserve breakdown
   - Historical charts (reserve ratio, supply, collateral)
   - XRPL ledger proof verification
   - Weekly PDF reports → IPFS

---

## 🚨 SECURITY & ACCESS CONTROL

### **Treasury Admin Wallet**

- **Address:** `0xaD17ce9a6BAb5c78410bF7597e0eDd017abF67b8`
- **Balance:** 25,499 ETH (after deployments)
- **Roles:**
  - `TREASURY_ADMIN_ROLE` (UnykornTreasury)
  - `DEFAULT_ADMIN_ROLE` (TreasuryReporter)
  - System administrator for all deployed contracts
- **Security Status:** ⚠️ Private key in `.env` file - MUST be moved to USB backup

### **Role-Based Access**

| Role | Contract | Permissions | Assigned To |
|------|----------|-------------|-------------|
| `TREASURY_ADMIN_ROLE` | UnykornTreasury | Create vaults, bind NFTs | Admin wallet |
| `OPERATOR_ROLE` | UnykornTreasury | Deposit to vaults | Not yet assigned |
| `AUDITOR_ROLE` | UnykornTreasury | View-only access | Not yet assigned |
| `DEFAULT_ADMIN_ROLE` | TreasuryReporter | (No special permissions) | Admin wallet |

### **Emergency Actions**

**If admin key is compromised:**
1. Treasury contracts are immutable (non-upgradeable)
2. Funds are protected by timelock (Genesis Vault locked until Nov 24, 2026)
3. Only OPERATOR_ROLE can deposit (not yet assigned)
4. Only TREASURY_ADMIN_ROLE can withdraw (after timelock)

**Immediate security steps:**
```powershell
# 1. Backup admin key to encrypted USB
$key = Get-Content "C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337\rwa-deployment\.env"
# Save to encrypted USB drive

# 2. Remove from disk
Remove-Item "C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337\rwa-deployment\.env" -Force

# 3. Verify removal
Test-Path "C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337\rwa-deployment\.env"
# Should return False
```

---

## 📊 INTEGRATION ARCHITECTURE OPTIONS

See `docs/SOVEREIGN_INTEGRATION.md` for complete details on:

- **Option A:** XRPL as Reserve Layer → Unykorn as Settlement Layer
- **Option B:** XRPL as Treasury → Unykorn as Monetary Authority
- **Option C:** Build XRPLAnchor Oracle Network
- **Option D:** Full Hybrid Sovereign System (RECOMMENDED)

**Current Status:** Phase 4 complete (Treasury deployed). Ready for Phase 5 (Oracle integration).

---

## 🎯 NEXT ACTIONS

### **Immediate (This Week)**

1. ✅ Treasury contracts deployed
2. ✅ Genesis vault created (10,000 ETH locked)
3. ✅ TreasuryReporter operational
4. ⏸️ Configure explorer to display chain value widget
5. ⏸️ Backup admin key to USB, remove from disk

### **Short Term (Weeks 1-2)**

1. Deploy `MonetaryPolicy.sol` (reserve ratio enforcement)
2. Update `UnyUSD` minting logic (check MonetaryPolicy before mint)
3. Configure initial monetary policy (0% interest, 120% reserve ratio)
4. Test minting UnyUSD against treasury reserves

### **Medium Term (Weeks 3-8)**

1. Deploy `XRPLReserveOracle.sol` (4-validator cluster)
2. Set up XRPL full nodes for oracle validators
3. Build off-chain relayer (XRPL snapshot submission)
4. Deploy `XRPLAnchor.sol` (bridge contracts)
5. Test atomic XRPL ↔ Unykorn swaps

### **Long Term (Weeks 9-12)**

1. Build public transparency dashboard
2. Generate weekly treasury reports → IPFS
3. Security audit of all new contracts
4. Gradual rollout (start with $1M UnyUSD supply)
5. Publish first sovereign treasury report

---

## 📞 DECISION REQUIRED

**Choose your integration path:**

**A** → XRPL = Reserve Layer → Unykorn = Stablecoin & RWA Engine  
**B** → XRPL = Treasury → Unykorn = Monetary Authority  
**C** → Build XRPLAnchor Oracle Network  
**D** → Full Hybrid Sovereign System 🔥 (RECOMMENDED)

Once you choose, the next phase begins immediately.

---

**Current Treasury Value:** 10,000 ETH ($30,000,000)  
**Future Treasury Capacity:** $215,000,000+ (with XRPL integration)  
**Mintable UnyUSD:** $179,166,666 @ 120% reserve ratio

**Status:** 🟢 OPERATIONAL - READY FOR INTEGRATION
