# 🟪 UNYKORN GENESIS DEPLOYMENT KIT

**One-time ritual to birth the Unykorn L1 sovereign chain.**

This is the production-grade, senior-engineered genesis deployment system that creates the immutable DNA and Genesis Flag NFT for the Unykorn mainnet.

---

## 🎯 PURPOSE

This kit deploys two fundamental contracts:

1. **UnykornGenesisDNA** - Four-chromosome sovereign genome (immutable chain identity)
2. **UnykornGenesisFlag** - Genesis NFT #0 (birth certificate)

These contracts establish the **Prime Ancestor** wallet and create the public birth record visible on the explorer.

---

## ⚠️ CRITICAL SECURITY REQUIREMENTS

**THE GENESIS DEPLOYER WALLET MUST BE RETIRED IMMEDIATELY AFTER DEPLOYMENT.**

- This wallet deploys ONLY these two contracts
- After deployment, the wallet becomes the "Prime Ancestor" - a historical artifact
- The private key must be stored securely and NEVER used again
- Any future use compromises the genesis integrity

---

## 📋 PREREQUISITES

- Node.js 18+ installed
- Access to Unykorn RPC: `https://rpc.unykorn.org`
- Sufficient native tokens for gas (send to genesis wallet before deployment)
- USB drive for secure key storage

---

## 🚀 DEPLOYMENT PROCEDURE

### Step 1: Install Dependencies

```bash
cd genesis-deployment
npm install
```

### Step 2: Generate Genesis Wallet

```bash
npm run generate-wallet
```

This creates:
- `genesis_private_key.txt` (private key)
- `genesis_mnemonic.txt` (recovery phrase)

**Immediately copy both files to USB drive.**

### Step 3: Fund Genesis Wallet

Send native tokens to the genesis wallet address (shown in terminal output).

Recommended: 0.1 ETH equivalent for gas.

### Step 4: Configure Environment

```bash
cp .env.example .env
```

Edit `.env` and add your genesis private key:

```
GENESIS_PRIVATE_KEY=0xYOUR_PRIVATE_KEY_FROM_STEP_2
```

### Step 5: Compile Contracts

```bash
npm run compile
```

### Step 6: Deploy to Unykorn Mainnet

```bash
npm run deploy:unykorn
```

Expected output:

```
========================================
    UNYKORN GENESIS DEPLOYMENT         
========================================

Deploying from: 0xGenesisAddress...
Chain ID: 1337

Deploying UnykornGenesisDNA...
✓ DNA contract deployed: 0xDNA_ADDRESS

Deploying UnykornGenesisFlag...
✓ Genesis Flag contract deployed: 0xFLAG_ADDRESS

========================================
    UNYKORN GENESIS COMPLETE           
========================================

DNA Contract: 0xDNA_ADDRESS
Flag Contract: 0xFLAG_ADDRESS
Genesis NFT #0 minted to: 0xGenesisAddress

🔍 Verify on explorer:
   https://scan.unykorn.org/address/0xDNA_ADDRESS
   https://scan.unykorn.org/address/0xFLAG_ADDRESS
```

### Step 7: RETIRE GENESIS DEPLOYER (MANDATORY)

**Execute immediately after successful deployment:**

```bash
# 1. Delete local key files
rm genesis_private_key.txt
rm genesis_mnemonic.txt

# 2. Clear environment variable
# Remove GENESIS_PRIVATE_KEY from .env

# 3. Remove from MetaMask
# Delete the account from MetaMask/wallet software

# 4. Secure USB drive
# Store USB in safe/vault - treat as historical artifact

# 5. Verify retirement
# Ensure wallet cannot be accessed from any device
```

---

## 📊 WHAT GETS DEPLOYED

### UnykornGenesisDNA Contract

**Immutable chain identity with four chromosomes:**

- `CHR_A`: Chromosome A (deterministic DNA)
- `CHR_B`: Chromosome B (deterministic DNA)
- `CHR_C`: Chromosome C (deterministic DNA)
- `CHR_D`: Chromosome D (deterministic DNA)
- `GENOME_HASH`: SHA-256 hash of (A, B, C, D, deployer, timestamp)
- `deployer`: Genesis wallet address (Prime Ancestor)
- `timestamp`: Unix timestamp of genesis birth

**Emits:** `GenomeBorn` event

### UnykornGenesisFlag Contract

**ERC-721 NFT - Genesis Birth Certificate:**

- Token ID: 0 (the only genesis NFT)
- Owner: Genesis deployer (Prime Ancestor)
- Metadata URI: `ipfs://unykorn.genesis.flag.metadata.json`
- Links to DNA contract for genome verification

**Emits:** `GenesisFlagMinted` event

---

## 🔍 VERIFICATION

After deployment, verify on explorer:

```
https://scan.unykorn.org/address/0xDNA_CONTRACT
https://scan.unykorn.org/address/0xFLAG_CONTRACT
```

**You should see:**

✓ Four chromosomes (CHR_A, CHR_B, CHR_C, CHR_D)  
✓ GENOME_HASH (unique chain identity)  
✓ GenomeBorn event with all DNA  
✓ Genesis Flag NFT #0 minted  
✓ GenesisFlagMinted event  
✓ Deployer address (Prime Ancestor)  
✓ Timestamp of genesis birth  

---

## 📁 PROJECT STRUCTURE

```
genesis-deployment/
├── contracts/
│   ├── UnykornGenesisDNA.sol       # Four-chromosome genome
│   └── UnykornGenesisFlag.sol      # Genesis NFT #0
├── scripts/
│   ├── generate_wallet.js          # Create genesis wallet
│   └── deploy_genesis.js           # Deploy contracts
├── hardhat.config.js               # Hardhat configuration
├── package.json                    # Dependencies
├── .env.example                    # Environment template
├── .gitignore                      # Security exclusions
└── README.md                       # This file
```

---

## 🎨 GENESIS METADATA (IPFS)

The Genesis Flag NFT points to IPFS metadata:

```json
{
  "name": "Unykorn Genesis Flag #0",
  "description": "Birth certificate of the Unykorn L1 sovereign chain. The first NFT ever minted on this blockchain, representing the Prime Ancestor deployment.",
  "image": "ipfs://unykorn.genesis.flag.png",
  "attributes": [
    {
      "trait_type": "Type",
      "value": "Genesis Flag"
    },
    {
      "trait_type": "Chain",
      "value": "Unykorn L1 (1337)"
    },
    {
      "trait_type": "Token ID",
      "value": "0"
    },
    {
      "trait_type": "Rarity",
      "value": "Unique"
    },
    {
      "trait_type": "Generation",
      "value": "Genesis (G0)"
    }
  ],
  "external_url": "https://unykorn.org/genesis"
}
```

---

## 🔐 SECURITY CONSIDERATIONS

### Genesis Wallet Security

**CRITICAL:** The genesis wallet is **not for production use**.

- ✅ Deploy genesis contracts
- ✅ Mint Genesis Flag NFT #0
- ❌ Deploy production contracts (use separate admin wallet)
- ❌ Receive user funds
- ❌ Participate in governance
- ❌ Sign any transactions after genesis

### Why Retire the Genesis Wallet?

1. **Historical Integrity**: Genesis wallet becomes immutable artifact
2. **Security**: No risk of compromise affecting genesis record
3. **Compliance**: Clear separation between genesis and operations
4. **Audit Trail**: Genesis transactions are cleanly isolated

### Post-Genesis Operations

All future deployments use **separate admin wallets**:

- Phase 2 RWA contracts → Production admin wallet
- Phase 3 Bridge contracts → Bridge admin wallet
- System upgrades → Proxy admin wallet
- Validator management → Validator operator wallet

**The genesis wallet remains retired forever.**

---

## 🎯 SUCCESS CRITERIA

Deployment is successful when:

✅ DNA contract deployed with four chromosomes  
✅ GENOME_HASH generated and immutable  
✅ GenomeBorn event emitted  
✅ Genesis Flag NFT #0 minted  
✅ GenesisFlagMinted event emitted  
✅ Both contracts visible on explorer  
✅ Source code verified on explorer  
✅ Genesis wallet retired (keys secured)  
✅ No further transactions from genesis wallet  

---

## 📞 TROUBLESHOOTING

### "Insufficient funds for gas"

**Solution:** Send more native tokens to genesis wallet before deployment.

### "Contract creation failed"

**Solution:** Ensure RPC is reachable: `curl -X POST https://rpc.unykorn.org -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}'`

### "Invalid private key"

**Solution:** Check `.env` file has correct format: `GENESIS_PRIVATE_KEY=0x...`

### "Network connection timeout"

**Solution:** Increase timeout in `hardhat.config.js`: `timeout: 120000`

---

## 📚 RELATED DOCUMENTATION

- [Phase 2 RWA Deployment](../docs/DEPLOYMENT_GUIDE.md)
- [Contract Architecture](../docs/ARCHITECTURE.md)
- [Explorer Reference](../docs/EXPLORERS.md)
- [Security Audit](../docs/SECURITY_AUDIT.md)

---

## 🏆 POST-DEPLOYMENT

After genesis deployment completes:

1. ✅ Verify contracts on explorer
2. ✅ Retire genesis wallet permanently
3. ✅ Document DNA contract address
4. ✅ Document Flag contract address
5. ✅ Create production admin wallets
6. ✅ Deploy Phase 2 RWA contracts (separate deployment)
7. ✅ Link RWA contracts to genesis DNA for provenance

---

## 📖 GENESIS PHILOSOPHY

The genesis deployment is a **one-time ritual** that establishes:

- **Immutable chain identity** (four-chromosome DNA)
- **Birth certificate** (Genesis Flag NFT #0)
- **Prime Ancestor** (genesis deployer wallet)
- **Historical timestamp** (unix time of creation)
- **Provenance chain** (all future contracts reference genesis)

This is **not just a deployment** — it's the **birth of a sovereign L1 chain**.

---

## ⚡ QUICK START (COPY/PASTE)

```bash
cd genesis-deployment
npm install
npm run generate-wallet
# Copy keys to USB
# Fund wallet with gas tokens
cp .env.example .env
# Edit .env with private key
npm run compile
npm run deploy:unykorn
# Verify on explorer
# RETIRE GENESIS WALLET IMMEDIATELY
rm genesis_private_key.txt genesis_mnemonic.txt
```

---

**Status:** 🟢 **READY FOR PRODUCTION DEPLOYMENT**

**Chain:** Unykorn L1 (Chain ID 1337)  
**RPC:** https://rpc.unykorn.org  
**Explorer:** https://scan.unykorn.org  

**Last Updated:** November 24, 2025
