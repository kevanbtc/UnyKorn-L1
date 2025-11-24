# Optima International Brands (OIB) - Tokenization Framework

**Building on:** Unykorn L1 (ChainID 1337)  
**Leveraging:** OptimaGlobal.ai infrastructure (WORLDLINE™ settlement + compliance)  
**Purpose:** Multi-brand consumer goods tokenization & stablecoin payment rails

---

## 📋 Executive Summary

Optima International Brands operates 11+ consumer brands across wellness, CBD, skincare, manufacturing, pets, fragrances, honey, beverages, petroleum, and financial services. This framework tokenizes each brand's revenue streams, inventory, and receivables on Unykorn L1, creating:

1. **OPUSD** - Universal stablecoin payment rail (e-money, fully reserved)
2. **Brand StableCredits** - Store-credit tokens per brand (loyalty, refunds, prepayments)
3. **RWA Instruments** - Securities for A/R notes, inventory financing, PO financing

**Key Benefits:**
- Unified payment infrastructure across all brands
- Lower payment processing fees (no card network fees)
- Programmable loyalty and refunds
- Working capital optimization via tokenized A/R
- Cross-brand liquidity pooling

---

## 🏢 Optima International Brands Portfolio

### Verified Brands (Operational)

| # | Brand | Category | Current Site | Primary Products |
|---|-------|----------|--------------|-----------------|
| 1 | **Optima Vitamins** | Wellness | [optimavitamins.us](https://optimavitamins.us) | 21-variety vitamin line, supplements |
| 2 | **Optima CBD** | CBD | [optimacbd.us](https://optimacbd.us) | Topicals, soft gels, pain relief |
| 3 | **Optima SkinCare** | Beauty | [optimaskincare.us](https://optimaskincare.us) | Bath bombs, moisturizers, CBD skincare |
| 4 | **Optima Manufacturing** | B2B Industrial | [optimamanufacturings.com](https://optimamanufacturings.com) | Bleach, disinfectants, cleaning supplies |

### Brand Tiles (Listed on OIB network)

| # | Brand | Category | Status | Notes |
|---|-------|----------|--------|-------|
| 5 | **Optima Honey** | Food & Beverage | Brand tile | Honey products |
| 6 | **Optima Pets** | Pet Care | Brand tile | Pet wellness products |
| 7 | **Optima Chocolate** | Food & Beverage | Brand tile | Site currently down |
| 8 | **HDI-2500** | Unknown | Brand tile | Site currently down |
| 9 | **Optima Petroleum** | Energy | Brand tile | Logistics/fuel procurement |
| 10 | **Optima Financial** | Financial Services | Brand tile | **Issuer entity** for OPUSD |
| 11 | **Optima Global Holdings** | Corporate | Brand tile | **Treasury/policy owner** |

---

## 🪙 Tokenization Architecture

### Layer 0: Governance & Compliance

**Issuer Structure:**
- **Optima Financial** → E-money issuer for OPUSD stablecoin
- **Optima Global Holdings** → Treasury, reserves management, cross-brand policy
- **ComplianceRegistry** → KYC/AML/sanctions screening (from OptimaGlobal.ai)
- **VaultProofNFT** → On-chain proof-of-reserves (daily attestations)

### Layer 1: OPUSD Stablecoin (Universal Payment Rail)

**OPUSD (Optima USD)**
- **Symbol:** OPUSD
- **Decimals:** 6
- **Type:** Fully reserved e-money stablecoin (1:1 USD peg)
- **Backing:** Cash + T-bills in segregated accounts
- **Issuer:** Optima Financial
- **Use Cases:**
  - Checkout payments (all DTC brands)
  - B2B settlement (Manufacturing)
  - Refunds and loyalty conversions
  - Affiliate/influencer payouts
  - Cross-brand internal settlement

**Key Features:**
- Mint/burn controlled by MintController (only custodian deposits trigger mints)
- Transfers gated by ComplianceRegistry (KYC/AML checks)
- Age/region restrictions for CBD compliance
- Pausable in emergencies
- Daily PoR updates via VaultProofNFT

**Integration Points:**
- Shopify plug-in (Vitamins, CBD, SkinCare)
- B2B invoice API (Manufacturing)
- Affiliate dashboard (auto-payouts)

### Layer 2: Brand StableCredits (Store-Credit Tokens)

**Non-tradable, brand-specific store credit (1:1 to USD value)**

| Token Symbol | Brand | Redeemable For | Transfer Policy |
|-------------|--------|----------------|-----------------|
| OPVIT-CRED | Optima Vitamins | Vitamins, supplements | Allow-list only (customers) |
| OPCBD-CRED | Optima CBD | CBD products | Allow-list + age/region gates |
| OPSKIN-CRED | Optima SkinCare | Skincare products | Allow-list only |
| OPMAN-CRED | Optima Manufacturing | B2B purchases, PO prepayments | Whitelist (distributors) |
| OPHNY-CRED | Optima Honey | Honey products | Allow-list only |
| OPPET-CRED | Optima Pets | Pet care products | Allow-list only |
| OPCHO-CRED | Optima Chocolate | Chocolate products | Allow-list only |
| HDI-CRED | HDI-2500 | TBD | TBD (site down) |

**Purpose:**
- Loyalty programs (earn credits on purchases)
- Refunds (issue credits instead of cash)
- Gift cards (pre-loaded credits)
- Subscription prepayments
- Promotional campaigns

**Redemption:**
- Credits redeemable 1:1 for products
- Can convert back to OPUSD per brand policy (e.g., 90-day expiration)
- Non-transferable to prevent secondary market

### Layer 3: RWA Instruments (Securities)

**For wholesale & manufacturing working capital**

#### A/R Notes (Accounts Receivable Tokenization)
- **Symbol:** OPT-AR-YYYYQX (e.g., OPT-AR-2026Q1)
- **Type:** ERC-1400 partitioned shares (senior/subordinated)
- **Underlying:** Pools of vetted invoices from Vitamins, CBD, SkinCare, Manufacturing
- **Tenor:** 30-90 days
- **Yield:** 6-12% APY (paid in OPUSD)
- **Eligibility:** Accredited investors only
- **Distributions:** Automated via smart contract as invoices are paid

#### Inventory Facilities
- **Symbol:** OPT-INV-YYYYX (e.g., OPT-INV-2026A)
- **Type:** Revolving credit facility backed by warehouse receipts
- **Underlying:** Finished goods inventory (Vitamins, Manufacturing)
- **LTV:** 50-70% (over-collateralized)
- **Tenor:** 6-12 months revolving
- **Yield:** 8-14% APY
- **Security:** First lien on inventory, insured

#### Purchase Order Finance
- **Symbol:** OPT-POF-#### (incremental)
- **Type:** Pre-shipment financing for large B2B POs
- **Underlying:** Confirmed purchase orders (Manufacturing)
- **Tenor:** 60-120 days
- **Yield:** 10-15% APY
- **Security:** PO assignment, UCC-1 filing, performance bond

**Compliance:**
- All RWAs restricted to accredited/QIB investors
- Whitelist enforcement via ComplianceRegistry
- Monthly PoR and concentration reports
- Automated distributions in OPUSD

### Layer 4: Petroleum & Energy (Special Handling)

**Optima Petroleum** - NOT a commodity-pegged stablecoin (regulatory complexity)

**Instead:**
- **Logistics Credits:** OPPET-LOG tokens for fuel procurement programs
- **Invoice Factoring:** Tokenize fuel invoices as A/R notes
- **PO Finance:** Pre-fund bulk fuel purchases for distributors

**Compliance:** Avoid commodity derivative regulations by focusing on invoice/PO financing

---

## 🔗 Integration with OptimaGlobal.ai Infrastructure

**Existing Infrastructure (Reuse):**

### WORLDLINE™ Settlement Layer
- **PolicyEngine** → Define brand-specific settlement rules
  - CBD age/region restrictions
  - Manufacturing wholesale limits
  - Cross-brand netting policies
- **LiquidityRouter** → Optimal rail selection for B2B settlements
  - Blockchain (instant, low cost for DTC)
  - SWIFT (T+1-T+3 for international Manufacturing)
  - Custodian (same-day for large B2B)
- **Worldline Orchestrator** → Execute settlements across all brands
  - Standard settlements (DTC checkouts)
  - PvP swaps (cross-brand internal)
  - DvP for RWA transactions

### Compliance Infrastructure
- **ComplianceRegistry** → KYC/AML for all token holders
  - Individual KYC (DTC customers)
  - Corporate KYC (B2B distributors)
  - Accredited investor verification (RWA buyers)
- **KYCRegistry** → Document verification
  - Age verification (CBD)
  - Business registration (Manufacturing distributors)
- **SanctionsOracle** → Real-time screening
  - OFAC SDN list
  - EU/UN sanctions lists
  - Transaction blocking for sanctioned addresses

---

## 📊 Smart Contract Stack (Unykorn L1)

### Core Contracts

1. **OPUSD.sol** (350 lines)
   - ERC-20 stablecoin with compliance gates
   - Mint/burn via MintController
   - Pause/blacklist/allow-list
   - VaultProof integration

2. **StableCredit.sol** (300 lines)
   - Brand-specific store credit tokens
   - Transfer restrictions (allow-list only)
   - Expiration logic
   - Redemption tracking

3. **VaultProofNFT.sol** (250 lines)
   - Proof-of-reserves attestations
   - Daily custodian statements
   - Chain-time anchoring
   - IPFS document hashes

4. **RWANote.sol** (ERC-1400) (400 lines)
   - Partitioned shares (senior/sub)
   - Whitelist enforcement
   - Distribution automation in OPUSD
   - Transfer restrictions

5. **MintController.sol** (200 lines)
   - Custodian deposit confirmation
   - Mint authorization (2-of-3 multisig)
   - Burn requests (redemptions)
   - Daily mint limits

### Integration Contracts (Existing)

6. **ComplianceRegistry.sol** (450 lines) ✅
7. **KYCRegistry.sol** (500 lines) ✅
8. **SanctionsOracle.sol** (450 lines) ✅
9. **PolicyEngine.sol** (550 lines) ✅
10. **LiquidityRouter.sol** (450 lines) ✅
11. **Worldline.sol** (500 lines) ✅

---

## 🚀 Operational Flows

### Flow 1: DTC Retail Checkout (Vitamins/CBD/SkinCare)

```
Customer adds products to cart (Shopify)
    ↓
Checkout: Pay with card OR OPUSD
    ↓
If card: Shopify processes payment
If OPUSD: Smart contract transfer with compliance check
    ↓
ComplianceRegistry.isCompliant(customer) ✓
SanctionsOracle.canTransact(customer) ✓
If CBD: Check age + region restrictions ✓
    ↓
Transfer OPUSD to merchant wallet
    ↓
Order fulfillment
    ↓
Loyalty: Issue brand StableCredits (e.g., 5% back in OPVIT-CRED)
```

### Flow 2: B2B Wholesale Settlement (Manufacturing)

```
Distributor places $50K PO (cleaning supplies)
    ↓
Optima Manufacturing confirms PO
    ↓
Distributor pays via:
  - OPUSD transfer (instant settlement)
  - Traditional wire → OPUSD mint → transfer
    ↓
PolicyEngine checks B2B settlement limits ✓
ComplianceRegistry verifies corporate KYC ✓
    ↓
Worldline.initiateSettlement()
    ↓
LiquidityRouter selects optimal rail (Custodian, same-day)
    ↓
Settlement complete → shipment triggered
    ↓
Early payment discount: Issue OPMAN-CRED (2% incentive)
```

### Flow 3: Affiliate Payout (Influencer Marketing)

```
Influencer generates $10K in Vitamins sales
    ↓
Smart contract tracks affiliate code
    ↓
15% commission = $1,500 earned
    ↓
Payout options:
  1. Auto-convert to OPUSD → withdraw to bank
  2. Convert to OPVIT-CRED → use for own purchases
    ↓
ComplianceRegistry checks influencer KYC ✓
    ↓
Transfer OPUSD to influencer wallet
    ↓
Tax reporting: On-chain transaction log exported
```

### Flow 4: RWA Investment (A/R Note Purchase)

```
Accredited investor wants to invest $100K
    ↓
ComplianceRegistry.isAccredited(investor) ✓
    ↓
Investor deposits $100K → OPUSD minted
    ↓
Purchase OPT-AR-2026Q1 tokens (invoice pool)
    ↓
Whitelist enforcement (ERC-1400 partition)
    ↓
Hold tokens for 90 days
    ↓
Invoices paid by customers → OPUSD flows to smart contract
    ↓
Monthly distributions: 8% APY paid in OPUSD
    ↓
Maturity: Principal + final interest returned in OPUSD
```

---

## 🛡️ Compliance & Risk Management

### E-Money Stablecoin (OPUSD)

**Regulatory Framework:**
- Ring-fenced reserves (safeguarded client funds)
- Daily proof-of-reserves on-chain
- Clear T&Cs: Claim on issuer, not interest-bearing
- No fractional reserve banking

**Reserve Composition:**
- 80-90% T-bills (short-duration, <6 months)
- 10-20% Cash (redemption buffer)
- Held at regulated custodian (separate from operating funds)

### CBD Compliance (OPCBD-CRED)

**Legal Requirements:**
- Block restricted regions (states where CBD illegal)
- Age verification (21+ in most states)
- THC content limits (<0.3% THC federal limit)
- Lab testing certificates (on-chain IPFS hashes)

**Smart Contract Implementation:**
- ComplianceRegistry.regionRestrictions[] mapping
- Transfer hook checks `msg.sender` region + age
- Reject transfers if non-compliant

### RWA Securities

**Offering Restrictions:**
- Reg D 506(c): Accredited investors only
- Verify accreditation via ComplianceRegistry
- General solicitation allowed (public marketing)
- Form D filing within 15 days

**Ongoing Compliance:**
- Monthly PoR reports (asset valuations)
- Quarterly distributions with 1099-DIV
- Annual financial statements
- Transfer restrictions (no secondary market without approval)

---

## 📅 Phased Rollout Plan

### Phase 0: Infrastructure (Weeks 1-3)

**Objective:** Stand up OPUSD + VaultProof + compliance gates

- [ ] Deploy OPUSD.sol on Unykorn L1
- [ ] Deploy MintController.sol (2-of-3 multisig with custodian)
- [ ] Deploy VaultProofNFT.sol
- [ ] Configure ComplianceRegistry for OIB brands
- [ ] Set up custodian account (segregated reserves)
- [ ] Wire Shopify plug-in for OPUSD payments (Vitamins, CBD, SkinCare)
- [ ] Test mint/burn flows with $10K test

**Deliverables:**
- OPUSD contract address on Unykorn L1
- Custodian integration live
- Daily PoR cadence established
- Shopify checkout functional

### Phase 1: DTC Retail Launch (Weeks 4-8)

**Objective:** Launch OPUSD payments + brand StableCredits for Vitamins, SkinCare, CBD

- [ ] Deploy StableCredit contracts (OPVIT-CRED, OPSKIN-CRED, OPCBD-CRED)
- [ ] Configure loyalty programs (5% back in credits)
- [ ] Launch affiliate payout system (OPUSD payouts)
- [ ] Enable refunds via StableCredits
- [ ] Marketing: "Pay with OPUSD, save 2% (no card fees)"

**Targets:**
- 100 customers using OPUSD checkout (first month)
- $50K transaction volume
- 500 StableCredit wallets created

### Phase 2: B2B Manufacturing Rails (Weeks 9-16)

**Objective:** Stand up OPMAN-CRED + PO finance for Manufacturing

- [ ] Deploy OPMAN-CRED (B2B store credit)
- [ ] Integrate WORLDLINE settlement for wholesale orders
- [ ] Launch PO finance pilot (1 distributor, $100K PO)
- [ ] Configure PolicyEngine for B2B settlement limits
- [ ] LiquidityRouter optimization (Custodian rail for same-day)

**Targets:**
- 5 distributors onboarded
- $500K PO financed via OPUSD
- 2% early-payment discount savings

### Phase 3: RWA Program (Months 5-6)

**Objective:** Launch A/R note program (ERC-1400) for institutional investors

- [ ] Deploy RWANote.sol (ERC-1400)
- [ ] Create first A/R pool (OPT-AR-2026Q1): $500K invoices
- [ ] Onboard 10 accredited investors
- [ ] Whitelist enforcement + KYC verification
- [ ] Monthly distribution automation in OPUSD

**Targets:**
- $500K raised from A/R notes
- 8-10% APY for investors
- 30-day reduction in DSO (days sales outstanding)

### Phase 4: Expand Brand Coverage (Months 7-12)

**Objective:** Add remaining brands (Honey, Pets, Chocolate, HDI-2500, Petroleum)

- [ ] Deploy StableCredits for all remaining brands
- [ ] Launch OPHNY-CRED for seasonal honey promos
- [ ] Configure OPPET-CRED for subscription boxes
- [ ] Test petroleum logistics credits (OPPET-LOG)
- [ ] Cross-brand liquidity pooling (consolidate reserves)

**Targets:**
- All 11 brands live on Unykorn L1
- $5M annual transaction volume across brands
- 10,000 active wallets

---

## 🧮 Token Economics

### OPUSD Supply Dynamics

**Mint Triggers:**
- Custodian deposits fiat → MintController mints OPUSD 1:1
- Customer card payments → Treasury converts to OPUSD internally

**Burn Triggers:**
- Customer redemption → OPUSD burned → fiat sent to bank
- Treasury rebalancing → burn excess supply

**Target Supply:** Dynamic (follows actual customer demand)
- Initial: $100K (Phase 0 test)
- Phase 1 target: $1M (DTC retail)
- Phase 2 target: $5M (B2B + retail)
- Phase 3 target: $10M (RWA program live)

### Brand StableCredit Issuance

**Loyalty Issuance:**
- 5% of purchase value → brand credits
- Example: $100 Vitamins purchase → 5 OPVIT-CRED issued

**Expiration Policy:**
- 12-month expiration (use-it-or-lose-it)
- 90-day warning notification
- Convert to OPUSD before expiration (1:1 redemption)

**Liability Management:**
- Track outstanding credits as liability on balance sheet
- Reserve 100% of credit value in OPUSD
- Monthly reconciliation (credits redeemed vs issued)

---

## 💼 Revenue Model

### Fee Structure

**OPUSD Transactions:**
- Mint: 0% (no fee to deposit fiat)
- Transfer: 0% (gas fees only, paid in ETH on Unykorn L1)
- Burn/Redeem: 0.1% (e.g., $1000 → $999 fiat, $1 fee)

**StableCredit Transactions:**
- Issuance: 0% (loyalty/promotional)
- Redemption: 0% (products only, no cash-out)
- Conversion to OPUSD: 2% (if allowed per brand policy)

**RWA Instruments:**
- Management fee: 0.25-0.50% annual (on AUM)
- Performance fee: 10% of yield above benchmark
- Distribution: 0% (automated in OPUSD)

### Revenue Projections (Year 1)

**DTC Retail (Vitamins, CBD, SkinCare):**
- $5M transaction volume
- 2% card fee savings → merchants keep
- 0.1% redemption fee → $5K revenue

**B2B Manufacturing:**
- $10M wholesale volume
- Early payment discount (2% incentive) → working capital savings
- PO finance fee (2-3%) → $200K-$300K revenue

**RWA Program:**
- $2M AUM (A/R notes)
- 0.50% management fee → $10K revenue
- Performance fee (10% of 8% yield above 6% benchmark) → $4K revenue

**Total Year 1 Revenue:** ~$220K-$320K (mostly from PO finance + management fees)

**Note:** Primary value = cost savings (card fees, working capital) + customer experience improvements

---

## 🔐 Security & Audit Plan

### Smart Contract Audits

**Phase 0 (Pre-Launch):**
- Internal code review (all contracts)
- Gas optimization pass
- OpenZeppelin contract library verification

**Phase 1 (Post-Launch):**
- External audit firm: CertiK, Trail of Bits, or OpenZeppelin
- Scope: OPUSD, MintController, VaultProofNFT, StableCredit
- Budget: $50K-$75K
- Timeline: 4-6 weeks

**Phase 3 (RWA Launch):**
- Second audit for RWANote (ERC-1400)
- Securities counsel review (legal compliance)
- Budget: $25K-$40K

### Operational Security

**Custodian Controls:**
- 2-of-3 multisig for minting (Optima Financial + Custodian + Independent Director)
- Daily reserve reconciliation
- Monthly third-party attestation (CPA firm)

**Smart Contract Controls:**
- Pause mechanism (emergency stop)
- Upgrade proxy (Transparent Proxy pattern)
- Role-based access control (OpenZeppelin AccessControl)
- Circuit breakers (daily mint/burn limits)

**Disaster Recovery:**
- Backup RPC nodes (redundant infrastructure)
- Key management (hardware wallets + MPC)
- Incident response playbook

---

## 📞 Next Steps & Decision Points

### Immediate Actions (This Week)

1. **Confirm Brand Priority:**
   - Which brands launch first? (Recommend: Vitamins → SkinCare → CBD → Manufacturing)
   - Which can wait for Phase 4? (Honey, Chocolate, HDI-2500, Petroleum)

2. **Custodian Selection:**
   - Name preferred custodian for reserves (e.g., Prime Trust, BitGo, Anchorage)
   - Initiate onboarding (2-4 weeks lead time)

3. **Legal Counsel:**
   - Engage securities counsel for RWA structure
   - E-money licensing review (state money transmitter licenses?)

4. **Shopify Integration:**
   - Which Shopify stores are ready? (Vitamins, CBD, SkinCare)
   - API keys + webhook configuration

### Open Questions

1. **Branding:**
   - Keep "Optima" branding on tokens or rebrand under "Unykorn"?
   - Current plan: OPUSD (Optima USD), but can change to UNY-USD if preferred

2. **Reserve Management:**
   - Who manages T-bill purchases? (Optima Financial treasury team?)
   - Target yield on reserves? (4-5% on T-bills currently)

3. **Regulatory Path:**
   - Pursue e-money license (state-by-state) or operate under exemptions?
   - RWA offering: Reg D 506(c) sufficient or pursue Reg A+ (public)?

4. **Liquidity Backstop:**
   - Need redemption guarantee? (e.g., Unykorn L1 treasury provides backstop liquidity)

---

## 📁 Deliverables

I can now generate:

1. **Smart Contracts:**
   - OPUSD.sol (ERC-20 stablecoin with compliance gates)
   - StableCredit.sol (brand store-credit tokens)
   - VaultProofNFT.sol (proof-of-reserves)
   - MintController.sol (mint/burn authorization)
   - RWANote.sol (ERC-1400 for A/R notes)

2. **Brand Mapping File:**
   - CSV with all 11 brands, token symbols, decimals, allow-list policies

3. **PoR Schema:**
   - JSON structure for VaultProofNFT attestations
   - Daily custodian statement format

4. **Integration Specs:**
   - Shopify plug-in API documentation
   - Webhook configuration for checkout
   - Affiliate payout API

5. **Compliance Disclosures:**
   - OPUSD Terms & Conditions
   - Brand StableCredit policies
   - RWA offering memorandum (template)

---

## 🎯 Recommendation: Start Lane

**Retail First (Vitamins/SkinCare/CBD)**

**Why:**
- Fastest time-to-value (existing DTC customers)
- Lower regulatory complexity (vs B2B securities)
- Customer experience benefits (loyalty, refunds)
- Marketing story: "Pay with crypto, earn rewards"

**Timeline to Launch:**
- Week 1-2: Deploy OPUSD + custodian setup
- Week 3-4: Shopify integration + StableCredits
- Week 5-6: Test with 100 beta customers
- Week 7-8: Public launch

**Then expand to Manufacturing B2B (higher volume, working capital benefits), then RWA program (institutional liquidity).**

---

**Ready to proceed? Which lane first: Retail (DTC) or Manufacturing (B2B)?**

**Or shall I generate the contract code for OPUSD + StableCredit immediately?**
