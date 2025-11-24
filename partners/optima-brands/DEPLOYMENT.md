# Optima International Brands - Token Deployment Guide

## Overview

This guide walks through deploying the complete Optima International Brands tokenization infrastructure on Unykorn L1.

## Prerequisites

1. **Funded Wallet:**
   - Deployer wallet with sufficient ETH for gas
   - Estimate: ~0.5 ETH for full deployment

2. **Environment Configuration:**
   - Copy `config/.env.example` to `config/.env`
   - Update all addresses and keys

3. **OptimaGlobal.ai Infrastructure:**
   - ComplianceRegistry deployed (from partners/optima-x)
   - KYCRegistry deployed
   - SanctionsOracle deployed
   - WORLDLINE contracts deployed (optional, for B2B)

## Deployment Sequence

### Phase 0: Foundation (Week 1-2)

#### Step 1: Deploy OPUSD Stablecoin

```bash
npm run deploy:opusd
```

**Verify deployment:**
```bash
npx hardhat verify --network unykorn <OPUSD_ADDRESS> "<ADMIN>" "<COMPLIANCE_REGISTRY>" "<FEE_COLLECTOR>"
```

**Post-deployment:**
- Update `.env` with OPUSD address
- Set up custodian integration
- Configure VaultProof for reserves
- Test mint/burn with $1000

#### Step 2: Configure Compliance

```bash
# Grant MINTER_ROLE to MintController
# Grant PAUSER_ROLE to emergency multisig
# Set daily circuit breakers
```

### Phase 1: DTC Retail (Week 3-8)

#### Step 3: Deploy Vitamins StableCredit

```bash
npm run deploy:credits:vitamins
```

**Configure loyalty:**
- Add customers to allow-list
- Set 5% loyalty rate
- Test issuance on purchase

#### Step 4: Deploy SkinCare StableCredit

```bash
npm run deploy:credits:skincare
```

#### Step 5: Deploy CBD StableCredit

```bash
npm run deploy:credits:cbd
```

**CBD Compliance:**
- Configure age verification (21+)
- Set region restrictions
- Block states: ID, IA, SD (or per state law)

### Phase 2: B2B Manufacturing (Week 9-16)

#### Step 6: Deploy Manufacturing StableCredit

```bash
npm run deploy:credits:manufacturing
```

**Configure B2B:**
- Whitelist distributors
- Set PO prepayment terms
- Configure WORLDLINE settlement

### Phase 3: Expand Brands (Month 7-12)

#### Step 7: Deploy Remaining Credits

```bash
npm run deploy:credits:all
```

This deploys:
- Optima Honey (OPHNY-CRED)
- Optima Pets (OPPET-CRED)
- Optima Chocolate (OPCHO-CRED)
- HDI-2500 (HDI-CRED)

## Integration Steps

### Shopify Integration

1. **Install OPUSD Payment Plugin:**
   ```bash
   # Contact Shopify support for custom payment gateway
   # Or use existing crypto payment processor
   ```

2. **Configure Webhooks:**
   ```javascript
   // orders/create -> Issue loyalty credits
   // orders/refund -> Issue refund credits
   // customers/create -> Add to allow-list
   ```

3. **Test Checkout:**
   - Place $10 test order
   - Verify OPUSD payment processed
   - Verify loyalty credits issued (5% = $0.50)

### WORLDLINE Settlement

1. **Configure Policy Rules:**
   ```javascript
   // CBD age/region restrictions
   // Manufacturing wholesale limits
   // Cross-brand netting policies
   ```

2. **Add Liquidity Pools:**
   ```javascript
   // Blockchain rail (instant, low cost for DTC)
   // SWIFT rail (T+1-T+3 for international)
   // Custodian rail (same-day for large B2B)
   ```

3. **Test Settlement:**
   ```javascript
   // Standard settlement (DTC checkout)
   // PvP swap (cross-brand internal)
   // DvP for RWA transactions
   ```

## Post-Deployment Checklist

### Security

- [ ] Verify all admin roles assigned correctly
- [ ] Test pause mechanism (emergency stop)
- [ ] Configure multisig for minting (2-of-3)
- [ ] Set daily mint/burn limits
- [ ] Enable blacklist for sanctioned addresses

### Compliance

- [ ] Import OFAC SDN sanctions list
- [ ] Configure KYC expiration (365 days)
- [ ] Set up PEP screening
- [ ] Test age verification (CBD)
- [ ] Test region restrictions (CBD)

### Reserves Management

- [ ] Fund custodian account ($100K initial)
- [ ] Deploy VaultProofNFT
- [ ] Set up daily attestation cadence
- [ ] Configure reserve composition (80% T-bills, 20% cash)
- [ ] Test redemption flow

### Monitoring

- [ ] Set up block explorer alerts
- [ ] Configure Sentry error tracking
- [ ] Enable Datadog metrics
- [ ] Create dashboard for daily volume
- [ ] Set up low-reserve alerts

## Testing Scenarios

### OPUSD Flow

1. **Mint:** Custodian deposits $1000 → OPUSD minted
2. **Transfer:** User A sends 100 OPUSD to User B
3. **Burn:** User requests redemption → OPUSD burned → fiat sent

### StableCredit Flow

1. **Issuance:** Customer purchases $100 → 5 OPVIT-CRED issued
2. **Redemption:** Customer redeems 5 credits for products
3. **Expiration:** Check credits expire after 365 days
4. **Conversion:** Convert 10 OPVIT-CRED → 9.8 OPUSD (2% fee)

### Compliance Flow

1. **KYC Check:** Transfer blocked if sender not KYC'd
2. **Sanctions:** Transfer blocked if receiver on OFAC list
3. **CBD Age:** Transfer blocked if under 21
4. **CBD Region:** Transfer blocked if in restricted state

## Troubleshooting

### Common Issues

**Issue:** "Daily mint limit exceeded"
- **Solution:** Wait for daily reset (UTC midnight) or increase limit

**Issue:** "Recipient not on allow-list"
- **Solution:** Add customer to allow-list via `addToAllowList()`

**Issue:** "OPUSD mint failed"
- **Solution:** Verify MINTER_ROLE granted to caller

**Issue:** "Transfer restricted"
- **Solution:** Check compliance status via `isCompliant()`

### Support Contacts

- Technical: dev@optimabrands.com
- Compliance: compliance@optimabrands.com
- Custodian: custody@primetrust.com
- Emergency: emergency@optimabrands.com

## Upgrade Path

### VaultProofNFT Deployment

```bash
# Coming soon
npm run deploy:vaultproof
```

### RWA Note Deployment

```bash
# Phase 3: A/R notes, inventory financing, PO finance
npm run deploy:rwa
```

### MintController Deployment

```bash
# 2-of-3 multisig for minting authorization
npm run deploy:mintcontroller
```

## Governance

### Role Management

**DEFAULT_ADMIN_ROLE:**
- Grant/revoke all other roles
- Update contract parameters
- Emergency pause

**MINTER_ROLE:**
- Mint OPUSD (MintController only)

**ISSUER_ROLE:**
- Issue brand StableCredits
- Batch issuance for loyalty

**COMPLIANCE_ROLE:**
- Blacklist addresses
- Update compliance registry

**PAUSER_ROLE:**
- Emergency pause (stop all transfers)

### Parameter Updates

```javascript
// OPUSD
setRedemptionFee(newFeeBps)
setCircuitBreakers(mintLimit, burnLimit)
setComplianceRegistry(newRegistry)

// StableCredit
setExpirationPeriod(newPeriod)
setOPUSDConversion(opusdContract, enabled, feeBps)
setAllowListEnabled(enabled)
```

## Roadmap

**Q1 2026:**
- Phase 0 complete (OPUSD + Compliance)
- Phase 1 complete (Vitamins, SkinCare, CBD)

**Q2 2026:**
- Phase 2 complete (Manufacturing B2B)
- VaultProofNFT deployed
- $1M transaction volume

**Q3 2026:**
- Phase 3 launch (RWA program)
- $500K A/R notes issued
- 10 accredited investors onboarded

**Q4 2026:**
- Phase 4 complete (all 11 brands)
- $5M annual transaction volume
- 10,000 active wallets

---

**Questions?** Contact: dev@optimabrands.com  
**Documentation:** https://docs.optimabrands.com  
**Explorer:** https://scan.unykorn.org
