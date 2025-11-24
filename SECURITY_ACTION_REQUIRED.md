# 🚨 URGENT: AWS Credentials Exposed - Action Required

## ⚠️ Security Issue
GitHub push protection detected exposed AWS credentials in git history (commit `23cad4c9`).

## 🔴 IMMEDIATE ACTIONS REQUIRED

### 1. **Revoke Exposed Credentials** (CRITICAL - Do this NOW)
```
AWS Access Key ID: AKIAXYSN4XJ2PUUIJGWM
```

**How to revoke:**
1. Go to AWS Console → IAM → Users
2. Find the user associated with this key
3. Go to "Security credentials" tab
4. Find access key `AKIAXYSN4XJ2PUUIJGWM`
5. Click "Actions" → **"Deactivate"** or **"Delete"**

### 2. **Generate New Credentials**
After revoking, generate new credentials with **minimal permissions**:
- Only `ec2:DescribeInstances`
- Only `ec2:StartInstances` (optional - can use console instead)
- No other permissions needed

### 3. **Allow GitHub Push** (Temporary)
Since credentials are revoked, you can safely allow the push:

**Option A: Use GitHub's Allow Links**
Click these links to allow (after credentials are revoked):
- https://github.com/kevanbtc/UnyKorn-L1/security/secret-scanning/unblock-secret/35vzQueVQPFBmFFZzGuLmgznfrM
- https://github.com/kevanbtc/UnyKorn-L1/security/secret-scanning/unblock-secret/35vzQz1saAaIHRIRpPd1a2phunV

**Option B: Force Push Without Old History**
```powershell
# WARNING: This rewrites git history
git filter-branch --force --index-filter \
  "git rm --cached --ignore-unmatch COMMANDS.md OPTIMIZE_AWS_INFRASTRUCTURE.ps1 OPTIMIZE_AWS_INFRASTRUCTURE_v2.ps1 PROMOTE_SPARE_TO_VALIDATOR.ps1 UNYKORN_MASTER.ps1" \
  --prune-empty --tag-name-filter cat -- --all

git push origin main --force
```

## 📊 Files Containing Credentials (Old Commits)
These files are in **old commit history** (not current working directory):
- `COMMANDS.md` (deleted/not in workspace)
- `OPTIMIZE_AWS_INFRASTRUCTURE.ps1`
- `OPTIMIZE_AWS_INFRASTRUCTURE_v2.ps1`
- `PROMOTE_SPARE_TO_VALIDATOR.ps1`
- `UNYKORN_MASTER.ps1`

## ✅ Files Already Fixed (Current Commit)
- `INFRASTRUCTURE_GUIDE.md` - Credentials replaced with placeholders
- `DEPLOYMENT_COMPLETE.md` - Security notes updated

## 🎯 Recommended Approach

### **SAFEST: Use Console + Allow Push**
1. ✅ Revoke AWS key `AKIAXYSN4XJ2PUUIJGWM` in IAM console
2. ✅ Click GitHub allow links above (safe after revocation)
3. ✅ Push will succeed
4. ✅ Use AWS Console for starting instances (no new keys needed)

### **Alternative: Generate New Keys**
Only if you need CLI automation:
1. Revoke old key
2. Generate new IAM user with minimal permissions
3. Store in environment variables (NOT in code)
4. Use: `aws configure` or `$env:AWS_ACCESS_KEY_ID`

## 📝 Going Forward

### **Never Commit Credentials**
Add to `.gitignore`:
```
*.pem
*.key
.env
.env.local
**/secrets/**
```

### **Use Environment Variables**
```powershell
# Set for session only
$env:AWS_ACCESS_KEY_ID = "your-key"
$env:AWS_SECRET_ACCESS_KEY = "your-secret"

# Or use AWS CLI profiles
aws configure --profile unykorn
```

### **Use AWS IAM Roles** (Best Practice)
When running on EC2:
- Attach IAM role to instance
- No credentials needed in code
- Automatic credential rotation

## 🔍 Verify Credentials Are Revoked

Check if key is still active:
```powershell
aws sts get-caller-identity --profile default
```

If command succeeds, credentials are still active → **REVOKE THEM**

---

## ✅ After Revocation: Safe to Proceed

Once `AKIAXYSN4XJ2PUUIJGWM` is revoked/deleted:
1. Click the GitHub allow links
2. Run: `git push origin main`
3. All your operational tools will be published ✅

---

**Current Status:**
- ✅ New tools created (CHECK_STATUS.ps1, deployment scripts)
- ✅ Documentation updated
- ✅ Credentials removed from current files
- ⚠️ Old commits contain credentials (being blocked by GitHub)
- 🔴 **ACTION NEEDED:** Revoke credentials, then allow push
