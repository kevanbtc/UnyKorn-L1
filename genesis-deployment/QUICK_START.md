# 🟪 GENESIS DEPLOYMENT - QUICK START GUIDE

**One-page deployment procedure for Unykorn L1 genesis contracts.**

---

## ⚡ PREREQUISITES CHECKLIST

- [ ] Node.js 18+ installed
- [ ] Access to `https://rpc.unykorn.org`
- [ ] USB drive for key storage
- [ ] 0.1 ETH equivalent for gas

---

## 🚀 DEPLOYMENT STEPS

### 1. Install Dependencies
```bash
cd genesis-deployment
npm install
```

### 2. Generate Genesis Wallet
```bash
npm run generate-wallet
```
**Immediately copy both `.txt` files to USB drive.**

### 3. Fund Wallet
Send gas tokens to the genesis wallet address shown in terminal.

### 4. Configure Environment
```bash
cp .env.example .env
# Edit .env and add: GENESIS_PRIVATE_KEY=0xYOUR_KEY
```

### 5. Deploy
```bash
npm run compile
npm run deploy:unykorn
```

### 6. Verify on Explorer
```
https://scan.unykorn.org/address/DNA_ADDRESS
https://scan.unykorn.org/address/FLAG_ADDRESS
```

### 7. RETIRE GENESIS WALLET (MANDATORY)
```bash
rm genesis_private_key.txt
rm genesis_mnemonic.txt
# Remove key from .env
# Remove from MetaMask
# Store USB securely
# NEVER use this wallet again
```

---

## ✅ SUCCESS CRITERIA

You're done when:

✅ DNA contract deployed  
✅ Genesis Flag NFT #0 minted  
✅ Both visible on explorer  
✅ Genesis wallet retired  

---

## 📞 TROUBLESHOOTING

**"Insufficient funds"** → Send more gas tokens  
**"Connection timeout"** → Check RPC: `curl -X POST https://rpc.unykorn.org`  
**"Invalid key"** → Check `.env` format: `GENESIS_PRIVATE_KEY=0x...`  

---

## ⚠️ SECURITY REMINDER

**THE GENESIS WALLET MUST BE RETIRED IMMEDIATELY AFTER DEPLOYMENT.**

This is not optional. The genesis wallet becomes a historical artifact (Prime Ancestor) and must never be used again.

---

**Full documentation:** `README.md`  
**Metadata guide:** `metadata/README.md`  
**Chain:** Unykorn L1 (1337)  
**RPC:** https://rpc.unykorn.org  
**Explorer:** https://scan.unykorn.org
