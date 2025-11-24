# Unykorn Validator Auto-Scaler

Safe, intelligent validator deployment that reuses spares before creating new instances.

## What This Does

Ensures Unykorn has the target number of validators by:

1. **Counting existing validators** (tagged `Role=UnykornValidator`)
2. **Repurposing spare instances** (tagged `Role=Spare` or `ReuseForValidator=true`)
3. **Creating new instances** if still needed

**Safety guarantee:** Will NEVER touch any EC2 instance unless explicitly tagged for reuse.

---

## Quick Start

### 1. Tag some instances as available for validator duty

```powershell
# Mark specific instances as reusable
.\TAG_INSTANCE_AS_SPARE.ps1 -InstanceIds "i-0abc123","i-0def456"

# Or manually in AWS Console:
# Add tag: Role = Spare
# Or tag: ReuseForValidator = true
```

### 2. Run the auto-scaler

```powershell
# Deploy to 4 validators (minimum viable production)
.\AUTO_SCALE_VALIDATORS.ps1 -TargetValidatorCount 4

# Deploy to 7 validators (professional-grade)
.\AUTO_SCALE_VALIDATORS.ps1 -TargetValidatorCount 7

# Dry run to see what would happen
.\AUTO_SCALE_VALIDATORS.ps1 -TargetValidatorCount 4 -DryRun
```

---

## How It Works

### Step 1: Count existing validators
```
Query: ec2 describe-instances
Filter: Role=UnykornValidator, State=running
Result: Currently have 1 validator
```

### Step 2: Find spare instances
```
Query 1: Role=Spare
Query 2: ReuseForValidator=true
Result: Found 2 spare instances available
```

### Step 3: Repurpose spares
For each spare:
1. Start instance (if stopped)
2. Wait for running state + SSH ready
3. SCP `DEPLOY_VALIDATOR_2_AWS.sh` to instance
4. SSH and run: `sudo bash /tmp/DEPLOY_VALIDATOR_2_AWS.sh`
5. Tag as `Role=UnykornValidator`

### Step 4: Create new instances (if still needed)
If not enough spares:
1. Find Ubuntu 22.04 AMI
2. Ensure security group exists (unykorn-validator-sg)
3. Launch `t3.medium` instances with 100GB storage
4. Auto-tag as `Role=UnykornValidator`

### Step 5: Summary
```
Before: 1 validator
Target: 4 validators
After:  4 validators
✅ Target achieved!
```

---

## Parameters

### `-TargetValidatorCount`
Number of validators to ensure are running.
- **4** = Minimum viable production (survives 1 failure)
- **7** = Professional-grade (survives 2 failures)
- **10+** = Institutional-grade (survives 3+ failures)

Default: `4`

### `-Region`
AWS region for validator deployment.

Default: `us-east-1`

### `-KeyPairName`
SSH key pair name for new instances.

Default: `donkx-fastrun`

### `-SSHKeyPath`
Path to SSH private key file.

Default: `C:\Users\Kevan\donk x\donkx-master`

### `-DryRun`
Show what would happen without making changes.

Default: `false`

---

## Example Workflows

### Scenario 1: Repurpose existing stopped instances

You have 3 stopped EC2 instances from old tests:

```powershell
# Tag them as reusable
.\TAG_INSTANCE_AS_SPARE.ps1 -InstanceIds "i-0abc123","i-0def456","i-0ghi789"

# Auto-scaler will reuse them
.\AUTO_SCALE_VALIDATORS.ps1 -TargetValidatorCount 4

# Result: 1 existing + 3 repurposed = 4 validators, $0 new EC2 cost
```

### Scenario 2: Mix of spares + new instances

You have 1 validator + 1 spare available:

```powershell
.\AUTO_SCALE_VALIDATORS.ps1 -TargetValidatorCount 4

# Result:
# - Repurposes 1 spare
# - Creates 2 new instances
# Total: 1 + 1 + 2 = 4 validators
```

### Scenario 3: Scale from 4 to 7 validators

```powershell
# Current: 4 validators running
.\AUTO_SCALE_VALIDATORS.ps1 -TargetValidatorCount 7

# Result:
# - Checks for spares first
# - Creates 3 new instances if no spares
# Total: 4 + 3 = 7 validators
```

### Scenario 4: Check current state without changes

```powershell
.\AUTO_SCALE_VALIDATORS.ps1 -TargetValidatorCount 4 -DryRun

# Output:
# ✅ Found 4 running validators
# ✅ Target met (4 >= 4). No action needed.
```

---

## Safety Features

### 1. Explicit tagging required
Will ONLY touch instances with:
- `Role = Spare`
- `ReuseForValidator = true`

Your XRPL nodes, other projects, etc. are safe unless you explicitly tag them.

### 2. State verification
- Checks instance state before modification
- Waits for instances to reach `running` before SSH
- Validates public IP/DNS exists

### 3. Graceful error handling
- Continues if one instance fails
- Provides detailed error messages
- Exits cleanly on AWS credential issues

### 4. No blind overwrites
- Never assumes "idle = available"
- Requires explicit opt-in via tags
- Dry-run mode for testing

---

## Cost Breakdown

Instance type: `t3.medium` ($0.0416/hour)

| Validators | Monthly Cost | Uptime | Fault Tolerance |
|------------|-------------|---------|-----------------|
| 1          | $30         | ❌ 0%   | 0 failures      |
| 4          | $120        | ✅ 99%  | 1 failure       |
| 7          | $210        | ✅ 99.5%| 2 failures      |
| 10         | $300        | ✅ 99.9%| 3 failures      |

*Assumes 24/7 uptime. Add 15% for data transfer, storage, etc.*

---

## Next Steps After Scaling

### 1. Verify validator synchronization

```powershell
.\MAINNET_MONITOR.ps1
```

Should show:
- All validators at same block height
- PeerCount = (TargetValidatorCount - 1)
- All validators producing blocks

### 2. Propose validators via RPC

For each new validator, collect its address and propose:

```powershell
Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST `
  -Headers @{"Content-Type"="application/json"} `
  -Body '{"jsonrpc":"2.0","method":"qbft_proposeValidatorVote","params":["0xVALIDATOR_ADDRESS",true],"id":1}'
```

### 3. Test fault tolerance

Stop 1 validator and verify chain continues:

```powershell
aws ec2 stop-instances --instance-ids i-0abc123

# Wait 30 seconds, check chain still producing blocks
Invoke-WebRequest https://rpc.unykorn.org -Method POST `
  -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","id":1}'
```

### 4. Update monitoring

Add new validators to your monitoring dashboard:

```powershell
# Edit MAINNET_MONITOR.ps1 to include new validator IPs
```

---

## Troubleshooting

### Error: "AWS CLI error: Unable to locate credentials"

```powershell
aws configure

# Enter:
# AWS Access Key ID: [your key]
# AWS Secret Access Key: [your secret]
# Default region: us-east-1
# Default output format: json
```

See: `FIX_AWS_CREDENTIALS.md`

### Error: "Key pair 'donkx-fastrun' not found"

```powershell
# List available key pairs
aws ec2 describe-key-pairs --region us-east-1

# Use an existing key
.\AUTO_SCALE_VALIDATORS.ps1 -KeyPairName "your-key-name"
```

### Error: "No public IP/DNS found"

Instance doesn't have public networking. Options:
1. Ensure instance is in public subnet
2. Enable "Auto-assign Public IP"
3. Attach Elastic IP
4. Use SSM Session Manager instead of SSH

### Validator deployed but not syncing

Check Besu logs:

```powershell
ssh -i "donk x\donkx-master" ubuntu@VALIDATOR_IP

sudo docker logs besu -f
```

Common issues:
- Bootnode unreachable (check security groups)
- Genesis file mismatch (verify genesis.json)
- Clock drift (run `sudo ntpdate -s time.nist.gov`)

---

## Files in This System

| File | Purpose |
|------|---------|
| `AUTO_SCALE_VALIDATORS.ps1` | Main auto-scaler script |
| `TAG_INSTANCE_AS_SPARE.ps1` | Tag instances for reuse |
| `DEPLOY_VALIDATOR_2_AWS.sh` | Validator installation script (uploaded to each instance) |
| `VALIDATOR_ROADMAP.md` | Strategic validator scaling guide |
| `FIX_AWS_CREDENTIALS.md` | AWS credential setup guide |

---

## Strategic Context

From `VALIDATOR_ROADMAP.md`:

**Enterprise QBFT chains (Unykorn's peer group):**
- BIS Project Agorá: 4-6 validators
- JPM Quorum: 7+ validators
- Singapore Project Ubin: 8 validators
- Polymesh: 16 validators

**Unykorn targets:**
- **4 validators** = Minimum viable (week 1)
- **7 validators** = Professional-grade (week 2-3)
- **10+ validators** = Institutional-grade (month 2-3)

You're NOT competing with Polygon (100+ validators) or Ethereum (1,000,000+ validators). You're competing with enterprise/permissioned chains that run 4-16 validators for $500-2000/month total infrastructure.

At 7 validators, Unykorn will be **comparable to JPM Quorum networks** and **government CBDC pilots**. That's the goal.
