# CLOUDFLARE_DASHBOARD_PURGE_INSTRUCTIONS.md

## ✅ CONFIRMED: Origin is Serving Correct Content

**Container Status:** ✓ Running for 37+ minutes  
**Origin Check:** ✓ Serving "Unykorn Mainnet Explorer"  
**RPC Health:** ✓ Block 18,135+  
**CORS:** ✓ Configured correctly  

**Problem:** Cloudflare edge cache has stale "Otterscan" HTML from Nov 21

---

## 🚀 SOLUTION: Purge Cloudflare Cache (2 minutes)

### Step 1: Open Cloudflare Dashboard
1. Go to: **https://dash.cloudflare.com**
2. Log in with your Cloudflare account
3. Select domain: **unykorn.org**

### Step 2: Navigate to Caching
1. In the left sidebar, click: **Caching**
2. Click the sub-menu: **Configuration**

### Step 3: Purge Cache
1. Scroll to "Purge Cache" section
2. Click button: **"Purge Everything"**
3. Confirm the purge action

**OR** for selective purge:
1. Click: **"Custom Purge"**
2. Select: **"By single file"** (URL tab)
3. Enter URLs:
   ```
   https://scan.unykorn.org/
   https://scan.unykorn.org/index.html
   ```
4. Click: **"Purge"**

### Step 4: Wait & Verify
1. Wait **60 seconds** for edge propagation
2. Open: **https://scan.unykorn.org**
3. Hard refresh: **Ctrl+Shift+R** (Windows) or **Cmd+Shift+R** (Mac)

---

## ✅ Expected Result

You should see:
- **Purple gradient background**
- **Title:** "Unykorn Mainnet Explorer"
- **Latest block number** updating every 10 seconds
- **Search functionality** for blocks, transactions, addresses

---

## 🔍 Verification

Run this to confirm cache is cleared:
```powershell
.\VERIFY_EXPLORER_HTML.ps1
```

All checks should pass:
- ✅ Explorer HTTP 200
- ✅ Title Match: "Unykorn Mainnet Explorer"
- ✅ Critical Markers: ethers.js + RPC reference present
- ✅ RPC Health: Block advancing
- ✅ CORS Config: Proper headers
- ✅ Container Running: Stable

---

## ⚠️ If Cache Persists

1. **Browser Cache:** Clear completely or use incognito mode
2. **DNS Cache:** May need to flush: `ipconfig /flushdns` (Windows)
3. **Wait Longer:** Global edge cache can take 5-10 minutes to fully propagate
4. **Verify Origin:** Run `.\FORCE_CLOUDFLARE_CACHE_PURGE.ps1` to confirm origin is still correct

---

## 📝 API Token Note

The provided API token has **Read** permissions but not **Purge** permissions.
To enable API purging in the future, update the token permissions at:
https://dash.cloudflare.com/profile/api-tokens

Required permission: **Zone.Cache Purge**
