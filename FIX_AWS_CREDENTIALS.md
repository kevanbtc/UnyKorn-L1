# AWS CREDENTIALS FIX GUIDE

## Problem

The validator deployment script fails with:

```
An error occurred (AuthFailure) when calling the DescribeImages operation:
AWS was not able to validate the provided access credentials
```

**Root Cause:** Your AWS CLI credentials either:
- Lack EC2 permissions (DescribeImages, RunInstances, etc.)
- Are from a different account/region
- Are expired/invalid

---

## Solution: Configure AWS CLI with Full EC2 Access

### Step 1: Find Your Current AWS Account

```powershell
aws sts get-caller-identity
```

This shows:
- **Account ID** (12-digit number)
- **User ARN** (arn:aws:iam::ACCOUNT:user/USERNAME)

**Verify this matches the account where `3.226.97.70` exists.**

---

### Step 2: Check Your Current Key Pair

```powershell
aws ec2 describe-key-pairs --region us-east-1 --query "KeyPairs[].KeyName"
```

Expected output:
```json
[
    "donkx-fastrun",
    "unykorn-validators",
    "some-other-key"
]
```

**If this fails with AuthFailure, your creds are wrong.**

---

### Step 3: Create New IAM User with EC2 Full Access

Go to AWS Console → IAM → Users → Add User:

1. **User name:** `unykorn-ec2-admin`
2. **Access type:** ☑ Programmatic access (Access key)
3. **Permissions:** Attach existing policy → `AmazonEC2FullAccess`
4. **Create user** → Download CSV with credentials

You'll get:
- Access Key ID: `AKIAIOSFODNN7EXAMPLE`
- Secret Access Key: `wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY`

---

### Step 4: Configure AWS CLI with New Credentials

```powershell
aws configure
```

Enter:
```
AWS Access Key ID [None]: AKIAIOSFODNN7EXAMPLE
AWS Secret Access Key [None]: wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY
Default region name [None]: us-east-1
Default output format [None]: json
```

---

### Step 5: Verify Permissions

```powershell
# Should return account info
aws sts get-caller-identity

# Should list AMIs (this was failing before)
aws ec2 describe-images --region us-east-1 --owners 099720109477 --filters "Name=name,Values=ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*" --query "Images[0].ImageId"

# Should list security groups
aws ec2 describe-security-groups --region us-east-1

# Should list your key pairs
aws ec2 describe-key-pairs --region us-east-1
```

**If all 4 commands succeed, you're ready.**

---

### Step 6: Deploy Validators

```powershell
cd C:\Users\Kevan\Projects\Crypto\unykorn-mainnet-1337

# Use a real key pair name from Step 2
.\DEPLOY_FULL_VALIDATOR_NETWORK.ps1 -KeyPairName "donkx-fastrun"
```

This will:
1. ✅ Create security group (ports 8545-8548, 30303-30306, 22)
2. ✅ Launch 3 EC2 t3.medium instances
3. ✅ Output IPs and instance IDs
4. ✅ Generate connection instructions

---

## Alternative: Use AWS SSO / Named Profiles

If you use AWS SSO or multiple profiles:

```powershell
# Configure named profile
aws configure --profile unykorn
# ... enter credentials

# Set as default for this session
$env:AWS_PROFILE = "unykorn"

# Verify
aws sts get-caller-identity --profile unykorn

# Deploy with profile
.\DEPLOY_FULL_VALIDATOR_NETWORK.ps1 -KeyPairName "your-key" -Profile "unykorn"
```

---

## Required IAM Permissions

Minimum policy for validator deployment:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "ec2:DescribeImages",
        "ec2:DescribeSecurityGroups",
        "ec2:CreateSecurityGroup",
        "ec2:AuthorizeSecurityGroupIngress",
        "ec2:DescribeKeyPairs",
        "ec2:RunInstances",
        "ec2:DescribeInstances",
        "ec2:CreateTags",
        "ec2:DescribeInstanceStatus"
      ],
      "Resource": "*"
    }
  ]
}
```

Or just use: `AmazonEC2FullAccess` (managed policy) while bootstrapping.

---

## Troubleshooting

### "No default VPC" error

```powershell
# List VPCs
aws ec2 describe-vpcs --region us-east-1

# Use specific VPC in script
# (Edit DEPLOY_FULL_VALIDATOR_NETWORK.ps1, line ~150)
```

### "InvalidKeyPair.NotFound"

```powershell
# List available key pairs
aws ec2 describe-key-pairs --region us-east-1

# Create new key pair
aws ec2 create-key-pair --key-name unykorn-validators --query 'KeyMaterial' --output text > unykorn-validators.pem
```

### "Service Quotas" error

You've hit EC2 instance limits. Go to:
- AWS Console → Service Quotas → EC2 → Request increase

---

## Once Fixed, Expected Output

```
[STEP 1/10] Verifying AWS credentials...
[OK] AWS credentials valid

[STEP 2/10] Checking for existing key pair...
[OK] Key pair 'donkx-fastrun' exists

[STEP 3/10] Creating validator launch template...
[OK] Found Ubuntu 22.04 AMI: ami-0c55b159cbfafe1f0

[STEP 4/10] Creating security group...
[OK] Security group created: sg-0a1b2c3d4e5f6g7h8

[STEP 5/10] Launching validator #2...
[OK] Instance launched: i-0a1b2c3d4e5f6g7h8 (18.233.123.45)

[STEP 6/10] Launching validator #3...
[OK] Instance launched: i-0a1b2c3d4e5f6g7h9 (18.233.123.46)

[STEP 7/10] Launching validator #4...
[OK] Instance launched: i-0a1b2c3d4e5f6g7ha (18.233.123.47)

[STEP 8/10] Waiting for instances to initialize...
[OK] All instances running

[STEP 9/10] Generating deployment guide...
[OK] VALIDATOR_DEPLOYMENT_GUIDE.txt created

[COMPLETE] 3 validators launched successfully
```

---

## Summary

**Before fix:**
- ❌ `aws ec2 describe-images` → AuthFailure
- ❌ Validator script dies at Step 3

**After fix:**
- ✅ `aws ec2 describe-images` → ami-0c55b159cbfafe1f0
- ✅ Validator script launches 3 EC2 instances
- ✅ PeerCount: 0 → 3 (4-validator BFT network)

Then SSH into each validator and run `DEPLOY_VALIDATOR_2_AWS.sh`.
