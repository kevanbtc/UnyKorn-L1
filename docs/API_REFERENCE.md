# Unykorn RWA Platform - API Reference

**Version:** 1.0.0  
**Network:** Unykorn Mainnet (Chain ID: 1337)  
**Last Updated:** November 24, 2025

---

## Table of Contents

1. [SystemConfig](#systemconfig)
2. [ComplianceRegistry](#complianceregistry)
3. [VaultProofNFT](#vaultproofnft)
4. [CollateralManager](#collateralmanager)
5. [UnyUSDStablecoin](#unyusdstablecoin)
6. [FractionalRWA](#fractionalrwa)
7. [Events](#events)
8. [Error Codes](#error-codes)

---

## SystemConfig

**Address:** TBD (deployed via 01_deploy_SystemConfig.js)

### Description
Central configuration contract managing protocol parameters, fee structures, and system-wide settings.

### Key Functions

#### `setProtocolFee(uint256 _newFee)`
```solidity
function setProtocolFee(uint256 _newFee) external onlyRole(ADMIN_ROLE)
```
**Parameters:**
- `_newFee`: New protocol fee in basis points (1 = 0.01%)

**Requirements:**
- Caller must have ADMIN_ROLE
- Fee must be ≤ MAX_PROTOCOL_FEE (500 bps / 5%)

**Emits:** `ProtocolFeeUpdated(uint256 oldFee, uint256 newFee)`

---

#### `setLiquidationThreshold(uint256 _newThreshold)`
```solidity
function setLiquidationThreshold(uint256 _newThreshold) external onlyRole(ADMIN_ROLE)
```
**Parameters:**
- `_newThreshold`: Collateralization ratio threshold (in basis points, e.g., 12000 = 120%)

**Requirements:**
- Caller must have ADMIN_ROLE
- Threshold must be between MIN_THRESHOLD (10000) and MAX_THRESHOLD (20000)

**Emits:** `LiquidationThresholdUpdated(uint256 oldThreshold, uint256 newThreshold)`

---

#### `pauseSystem()` / `unpauseSystem()`
```solidity
function pauseSystem() external onlyRole(EMERGENCY_ROLE)
function unpauseSystem() external onlyRole(ADMIN_ROLE)
```
Emergency controls for system-wide pause/unpause.

**Emits:** `SystemPaused()` / `SystemUnpaused()`

---

## ComplianceRegistry

**Address:** TBD (deployed via 02_deploy_ComplianceRegistry.js)

### Description
KYC/AML compliance registry with jurisdiction-based access controls and accredited investor verification.

### Key Functions

#### `updateProfile(...)`
```solidity
function updateProfile(
    address _user,
    bool _hasKYC,
    bool _accreditedInvestor,
    uint256 _kycExpiry,
    string calldata _jurisdiction
) external onlyRole(COMPLIANCE_ROLE)
```
**Parameters:**
- `_user`: Address of the user
- `_hasKYC`: KYC verification status
- `_accreditedInvestor`: Accredited investor status
- `_kycExpiry`: KYC expiration timestamp (0 = no expiry)
- `_jurisdiction`: ISO country code (e.g., "US", "EU")

**Requirements:**
- Caller must have COMPLIANCE_ROLE
- Valid jurisdiction format

**Emits:** `ProfileUpdated(address indexed user, bool hasKYC, string jurisdiction)`

---

#### `isCompliant(address _user)`
```solidity
function isCompliant(address _user) external view returns (bool)
```
**Returns:** `true` if user has valid KYC and is not expired

---

#### `canInvestInJurisdiction(address _user, string memory _jurisdiction)`
```solidity
function canInvestInJurisdiction(
    address _user,
    string memory _jurisdiction
) external view returns (bool)
```
**Returns:** `true` if user's jurisdiction matches and they're compliant

---

## VaultProofNFT

**Address:** TBD (deployed via 03_deploy_VaultProofNFT.js)

### Description
ERC721 NFT representing proof of physical asset custody in secure vaults. Each NFT contains IPFS proof hash, USD valuation, and jurisdiction metadata.

### Key Functions

#### `mintAsset(...)`
```solidity
function mintAsset(
    address _to,
    bytes32 _proofCID,
    uint256 _valuationUSD,
    string calldata _jurisdiction
) external onlyRole(NOTARY_ROLE) returns (uint256 tokenId)
```
**Parameters:**
- `_to`: Recipient address (must be KYC-compliant)
- `_proofCID`: IPFS content hash of vault proof document
- `_valuationUSD`: USD valuation in wei (18 decimals)
- `_jurisdiction`: Asset jurisdiction

**Requirements:**
- Caller must have NOTARY_ROLE
- Recipient must pass compliance checks

**Returns:** `tokenId` of newly minted NFT

**Emits:** `AssetMinted(uint256 indexed tokenId, address indexed owner, uint256 valuationUSD)`

---

#### `updateValuation(uint256 _tokenId, uint256 _newValuation)`
```solidity
function updateValuation(
    uint256 _tokenId,
    uint256 _newValuation
) external onlyRole(NOTARY_ROLE)
```
Updates the USD valuation for periodic reappraisals.

**Emits:** `ValuationUpdated(uint256 indexed tokenId, uint256 oldValuation, uint256 newValuation)`

---

#### `getAssetDetails(uint256 _tokenId)`
```solidity
function getAssetDetails(uint256 _tokenId) external view returns (
    bytes32 proofCID,
    uint256 valuationUSD,
    string memory jurisdiction,
    uint256 mintedAt
)
```
Returns full metadata for a vault NFT.

---

## CollateralManager

**Address:** TBD (deployed via 04_deploy_CollateralManager.js)

### Description
Manages collateral deposits, health factors, and liquidation mechanics for the stablecoin system.

### Key Functions

#### `depositCollateral(uint256 _vaultNFTId)`
```solidity
function depositCollateral(uint256 _vaultNFTId) external nonReentrant whenNotPaused
```
**Parameters:**
- `_vaultNFTId`: Token ID of VaultProofNFT to deposit

**Requirements:**
- Caller must own the NFT
- NFT not already deposited
- System not paused

**Emits:** `CollateralDeposited(address indexed user, uint256 indexed tokenId, uint256 valuationUSD)`

---

#### `withdrawCollateral(uint256 _vaultNFTId)`
```solidity
function withdrawCollateral(uint256 _vaultNFTId) external nonReentrant
```
**Requirements:**
- Caller owns the deposit
- No outstanding debt OR health factor remains safe after withdrawal

**Emits:** `CollateralWithdrawn(address indexed user, uint256 indexed tokenId)`

---

#### `getHealthFactor(address _user)`
```solidity
function getHealthFactor(address _user) external view returns (uint256)
```
**Returns:** Health factor in 18 decimals (e.g., 1.5e18 = 150% collateralization)

Formula: `(totalCollateralValue * 1e18) / totalDebt`

---

#### `liquidate(address _user)`
```solidity
function liquidate(address _user) external nonReentrant
```
Liquidates undercollateralized positions.

**Requirements:**
- User's health factor < liquidation threshold
- Liquidator receives liquidation bonus

**Emits:** `Liquidated(address indexed user, address indexed liquidator, uint256 collateralSeized)`

---

## UnyUSDStablecoin

**Address:** TBD (deployed via 05_deploy_UnyUSDStablecoin.js)

### Description
ERC20 stablecoin (unyUSD) backed by RWA collateral. Pegged 1:1 to USD.

### Key Functions

#### `mint(address _to, uint256 _amount)`
```solidity
function mint(address _to, uint256 _amount) external onlyRole(MINTER_ROLE)
```
**Requirements:**
- Caller must have MINTER_ROLE (typically CollateralManager)
- Recipient must be KYC-compliant

**Emits:** `Minted(address indexed to, uint256 amount)`

---

#### `burn(uint256 _amount)`
```solidity
function burn(uint256 _amount) external
```
Burns stablecoin from caller's balance (used for debt repayment).

**Emits:** `Burned(address indexed from, uint256 amount)`

---

#### `transfer()` / `transferFrom()`
Standard ERC20 with compliance checks:
- Both sender and receiver must be KYC-compliant
- Transfers blocked if system paused

---

## FractionalRWA

**Address:** TBD (deployed via 06_deploy_FractionalRWA.js)

### Description
ERC1155 multi-token standard for fractional ownership of RWA vault NFTs.

### Key Functions

#### `fractionalize(uint256 _vaultNFTId, uint256 _totalShares)`
```solidity
function fractionalize(
    uint256 _vaultNFTId,
    uint256 _totalShares
) external nonReentrant returns (uint256 fractionalTokenId)
```
**Parameters:**
- `_vaultNFTId`: VaultProofNFT to fractionalize
- `_totalShares`: Number of shares to create (e.g., 1000 shares)

**Requirements:**
- Caller owns the NFT
- NFT not already fractionalized
- NFT must be approved for transfer

**Returns:** New fractional token ID (ERC1155)

**Emits:** `Fractionalized(uint256 indexed vaultNFTId, uint256 indexed fractionalTokenId, uint256 totalShares)`

---

#### `buyShares(uint256 _fractionalTokenId, uint256 _shares)`
```solidity
function buyShares(
    uint256 _fractionalTokenId,
    uint256 _shares
) external payable nonReentrant
```
Purchase fractional shares (payment in ETH).

**Requirements:**
- Buyer is KYC-compliant
- Sufficient shares available
- Correct ETH payment sent

**Emits:** `SharesPurchased(address indexed buyer, uint256 indexed tokenId, uint256 shares, uint256 pricePaid)`

---

#### `redeemAll(uint256 _fractionalTokenId)`
```solidity
function redeemAll(uint256 _fractionalTokenId) external nonReentrant
```
Redeem all shares (100%) for the underlying VaultProofNFT.

**Requirements:**
- Caller owns 100% of shares

**Emits:** `Redeemed(uint256 indexed fractionalTokenId, address indexed redeemer)`

---

## Events

### SystemConfig Events
- `ProtocolFeeUpdated(uint256 oldFee, uint256 newFee)`
- `LiquidationThresholdUpdated(uint256 oldThreshold, uint256 newThreshold)`
- `SystemPaused()` / `SystemUnpaused()`

### ComplianceRegistry Events
- `ProfileUpdated(address indexed user, bool hasKYC, string jurisdiction)`
- `ComplianceOfficerAdded(address indexed officer)`

### VaultProofNFT Events
- `AssetMinted(uint256 indexed tokenId, address indexed owner, uint256 valuationUSD)`
- `ValuationUpdated(uint256 indexed tokenId, uint256 oldValuation, uint256 newValuation)`

### CollateralManager Events
- `CollateralDeposited(address indexed user, uint256 indexed tokenId, uint256 valuationUSD)`
- `CollateralWithdrawn(address indexed user, uint256 indexed tokenId)`
- `Liquidated(address indexed user, address indexed liquidator, uint256 collateralSeized)`

### UnyUSDStablecoin Events
- `Minted(address indexed to, uint256 amount)`
- `Burned(address indexed from, uint256 amount)`

### FractionalRWA Events
- `Fractionalized(uint256 indexed vaultNFTId, uint256 indexed fractionalTokenId, uint256 totalShares)`
- `SharesPurchased(address indexed buyer, uint256 indexed tokenId, uint256 shares, uint256 pricePaid)`
- `Redeemed(uint256 indexed fractionalTokenId, address indexed redeemer)`

---

## Error Codes

### Common Errors
- `NotAuthorized()` - Caller lacks required role
- `SystemPaused()` - Operation blocked during pause
- `InvalidInput()` - Parameter validation failed

### Compliance Errors
- `NotCompliant()` - User failed KYC/AML checks
- `KYCExpired()` - User's KYC verification expired
- `JurisdictionMismatch()` - Operation not allowed in user's jurisdiction

### Collateral Errors
- `InsufficientCollateral()` - Health factor below threshold
- `CollateralNotFound()` - NFT not deposited
- `AlreadyDeposited()` - NFT already in collateral pool

### Stablecoin Errors
- `MintCapExceeded()` - Total supply exceeds configured cap
- `InsufficientBalance()` - Not enough tokens to burn

### Fractional Errors
- `NotFullOwner()` - Must own 100% of shares to redeem
- `AlreadyFractionalized()` - NFT already split
- `InsufficientShares()` - Not enough shares available

---

## Gas Estimates

| Function | Estimated Gas |
|----------|---------------|
| `mintAsset()` | ~150,000 |
| `depositCollateral()` | ~180,000 |
| `mint (stablecoin)` | ~80,000 |
| `fractionalize()` | ~200,000 |
| `liquidate()` | ~250,000 |
| `updateProfile()` | ~60,000 |

*Gas estimates based on Unykorn Mainnet with standard EVM opcodes.*

---

## SDK Integration Examples

### JavaScript (ethers.js)

```javascript
const { ethers } = require("ethers");

// Connect to Unykorn Mainnet
const provider = new ethers.JsonRpcProvider("http://3.226.97.70:8545");
const wallet = new ethers.Wallet("YOUR_PRIVATE_KEY", provider);

// Load contracts
const vaultNFT = new ethers.Contract(VAULT_NFT_ADDRESS, VAULT_NFT_ABI, wallet);
const collateralManager = new ethers.Contract(COLLATERAL_MANAGER_ADDRESS, COLLATERAL_MANAGER_ABI, wallet);

// Deposit collateral
const tx = await collateralManager.depositCollateral(tokenId);
await tx.wait();
console.log("Collateral deposited!");
```

### Python (web3.py)

```python
from web3 import Web3

w3 = Web3(Web3.HTTPProvider("http://3.226.97.70:8545"))
account = w3.eth.account.from_key("YOUR_PRIVATE_KEY")

# Load contract
vault_nft = w3.eth.contract(address=VAULT_NFT_ADDRESS, abi=VAULT_NFT_ABI)

# Check valuation
details = vault_nft.functions.getAssetDetails(token_id).call()
print(f"Valuation: ${details[1] / 10**18} USD")
```

---

## Support

- **Documentation:** [https://docs.unykorn.com](https://docs.unykorn.com)
- **Block Explorer:** [https://explorer.unykorn.com](https://explorer.unykorn.com)
- **Discord:** [https://discord.gg/unykorn](https://discord.gg/unykorn)
- **GitHub:** [https://github.com/unykorn/mainnet-1337](https://github.com/unykorn/mainnet-1337)

---

*This API reference is automatically generated from contract ABIs and inline documentation.*
