# 🎨 UNYKORN GENESIS METADATA & ASSETS

This directory contains the official metadata and digital assets for the Unykorn Genesis deployment.

---

## 📄 FILES

### genesis-flag-metadata.json
Complete ERC-721 metadata for the Genesis Flag NFT #0.

**Purpose:** Describes the genesis birth certificate NFT  
**Standard:** ERC-721 Metadata Standard  
**IPFS Ready:** Yes  
**Status:** Production-ready  

**Contents:**
- Name: "Unykorn Genesis Flag #0"
- Description: Birth certificate text
- Image URI: IPFS link (to be uploaded)
- Attributes: 10 traits (Type, Chain, Token ID, etc.)
- External URL: https://unykorn.org/genesis

### birth-certificate.json
Official "Birth of Unykorn" JSON certificate.

**Purpose:** Human-readable genesis record  
**Audience:** Auditors, investors, compliance officers  
**Status:** Template (fill after deployment)  

**Contains:**
- Complete chain specifications
- All deployed contracts
- Infrastructure details
- Test coverage metrics
- Observability stack
- Documentation inventory
- Verification links
- Legal compliance status

---

## 🚀 USAGE

### After Genesis Deployment

1. **Fill deployment data:**
   - Replace `TO_BE_FILLED_AFTER_DEPLOYMENT` with actual addresses
   - Update timestamps
   - Record GENOME_HASH

2. **Upload to IPFS:**
   ```bash
   # Install IPFS CLI (if not already installed)
   # https://docs.ipfs.tech/install/
   
   # Upload genesis flag metadata
   ipfs add genesis-flag-metadata.json
   # Returns: QmGenesisFlagMetadata...
   
   # Upload birth certificate
   ipfs add birth-certificate.json
   # Returns: QmBirthCertificate...
   
   # Pin to ensure persistence
   ipfs pin add QmGenesisFlagMetadata...
   ipfs pin add QmBirthCertificate...
   ```

3. **Update contract:**
   - The Genesis Flag NFT already points to: `ipfs://unykorn.genesis.flag.metadata.json`
   - This URI should resolve to your uploaded metadata CID

4. **Distribute certificate:**
   - Publish birth certificate JSON on official website
   - Include in whitepaper appendix
   - Provide to auditors and compliance officers
   - Archive for historical record

---

## 🎨 VISUAL ASSETS (TO BE CREATED)

### Genesis Flag Image
**File:** `genesis-flag-image.png` (not included, create separately)  
**Specs:**
- Dimensions: 1000x1000px
- Format: PNG with transparency
- Style: Unykorn brand colors (purple #7B2CBF)
- Elements: Four DNA strands, genesis timestamp, chain ID

**Recommended design:**
- Background: Deep purple gradient
- Center: Four intertwined DNA helices (representing chromosomes)
- Top: "UNYKORN GENESIS" text
- Bottom: "CHAIN ID 1337" text
- Corner: Genesis timestamp
- Border: Hexagonal frame

### Genesis Flag Animation (Optional)
**File:** `genesis-flag-animation.mp4` (not included, optional)  
**Specs:**
- Format: MP4 or WebM
- Duration: 10 seconds looped
- Resolution: 1000x1000px
- Animation: DNA helices rotating, particles emerging

---

## 📋 METADATA STANDARD COMPLIANCE

### ERC-721 Metadata Schema
The `genesis-flag-metadata.json` follows the official ERC-721 Metadata Standard:

✅ `name` - Token name  
✅ `description` - Detailed description  
✅ `image` - IPFS image URI  
✅ `attributes` - Array of traits  
✅ `external_url` - Official website  
✅ `animation_url` - Optional video/animation  

### OpenSea Compatibility
Additional fields for marketplace display:

✅ `background_color` - Hex color  
✅ `properties.category` - Classification  
✅ `properties.collection` - Collection name  
✅ `properties.creators` - Creator attribution  

---

## 🔒 SECURITY NOTES

### IPFS Pinning
After uploading, **pin the files permanently**:

```bash
# Pin to local IPFS node
ipfs pin add QmYourCID

# Pin to Pinata (recommended for production)
# https://pinata.cloud/

# Pin to Web3.Storage (alternative)
# https://web3.storage/
```

### Backup Strategy
- Keep local copies of all JSON files
- Upload to multiple IPFS pinning services
- Store CIDs in README
- Include in git repository (except private keys)

---

## 📊 CERTIFICATE VERIFICATION

Anyone can verify the genesis certificate on-chain:

```javascript
// Read DNA contract
const dna = await ethers.getContractAt("UnykornGenesisDNA", DNA_ADDRESS);

// Verify genome hash
const genomeHash = await dna.GENOME_HASH();
console.log("Genome Hash:", genomeHash);

// Verify chromosomes
const chrA = await dna.CHR_A();
const chrB = await dna.CHR_B();
const chrC = await dna.CHR_C();
const chrD = await dna.CHR_D();

// Compare with birth certificate
// All values should match certificate JSON
```

---

## 🎯 CHECKLIST

Before publishing:

- [ ] Genesis deployment complete
- [ ] DNA contract address recorded
- [ ] Flag contract address recorded
- [ ] GENOME_HASH recorded
- [ ] Deployer address recorded
- [ ] Timestamps recorded
- [ ] All `TO_BE_FILLED` placeholders replaced
- [ ] Metadata uploaded to IPFS
- [ ] IPFS CIDs recorded
- [ ] Files pinned permanently
- [ ] Birth certificate published on website
- [ ] Explorer links verified
- [ ] Source code verified on explorer

---

## 🔗 RELATED LINKS

- Genesis Deployment Guide: `../README.md`
- Unykorn Website: https://unykorn.org
- Explorer: https://scan.unykorn.org
- RPC: https://rpc.unykorn.org

---

**Status:** 🟢 **READY FOR GENESIS DEPLOYMENT**

After deployment, update this README with actual IPFS CIDs and contract addresses.
