# FORCE_CLOUDFLARE_CACHE_PURGE.ps1
# Nuclear option: Bypass all caching and fetch directly from origin

Write-Host "=== CLOUDFLARE CACHE DIAGNOSIS ===" -ForegroundColor Cyan
Write-Host ""

# Test 1: What is Cloudflare serving?
Write-Host "1. Cloudflare Edge Content:" -ForegroundColor Yellow
$cfResp = Invoke-WebRequest -Uri "https://scan.unykorn.org" -UseBasicParsing
$cfTitle = if ($cfResp.Content -match "<title>([^<]+)</title>") { $matches[1] } else { "NOT FOUND" }
Write-Host "   Title: $cfTitle" -ForegroundColor $(if ($cfTitle -eq "Unykorn Mainnet Explorer") { "Green" } else { "Red" })
Write-Host "   CF-Cache-Status: $($cfResp.Headers['CF-Cache-Status'])" -ForegroundColor Gray
Write-Host ""

# Test 2: What is origin serving?
Write-Host "2. Origin Server Content (bypassing Cloudflare):" -ForegroundColor Yellow
$originResp = ssh -o StrictHostKeyChecking=no -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "curl -s http://localhost:4000 | grep -oP '<title>\K[^<]+'"
Write-Host "   Title: $originResp" -ForegroundColor $(if ($originResp -eq "Unykorn Mainnet Explorer") { "Green" } else { "Red" })
Write-Host ""

# Test 3: Cache age
Write-Host "3. Cache Information:" -ForegroundColor Yellow
Write-Host "   Last-Modified: $($cfResp.Headers['Last-Modified'])" -ForegroundColor Gray
$ageHeader = if ($cfResp.Headers['Age']) { $cfResp.Headers['Age'] } else { 'N/A' }
Write-Host "   Age: $ageHeader" -ForegroundColor Gray
Write-Host ""

# Diagnosis
if ($cfTitle -ne "Unykorn Mainnet Explorer" -and $originResp -eq "Unykorn Mainnet Explorer") {
    Write-Host "=== DIAGNOSIS: CLOUDFLARE CACHE STALE ===" -ForegroundColor Red
    Write-Host ""
    Write-Host "The origin is serving correct content, but Cloudflare edge is cached." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "SOLUTIONS (in order of preference):" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Option 1: Cloudflare Dashboard Purge (RECOMMENDED)" -ForegroundColor Green
    Write-Host "  1. Go to: https://dash.cloudflare.com" -ForegroundColor White
    Write-Host "  2. Select: unykorn.org domain" -ForegroundColor White
    Write-Host "  3. Navigate: Caching → Configuration" -ForegroundColor White
    Write-Host "  4. Click: 'Purge Everything'" -ForegroundColor White
    Write-Host "  5. Wait 60 seconds" -ForegroundColor White
    Write-Host "  6. Hard refresh browser: Ctrl+Shift+R" -ForegroundColor White
    Write-Host ""
    
    Write-Host "Option 2: Wait for TTL Expiration" -ForegroundColor Yellow
    Write-Host "  Cloudflare cache may expire naturally in 5-30 minutes" -ForegroundColor White
    Write-Host ""
    
    Write-Host "Option 3: API Purge (requires credentials)" -ForegroundColor Yellow
    Write-Host "  Set environment variables and run CLEAR_EXPLORER_CACHE.ps1" -ForegroundColor White
    Write-Host "  `$env:CF_ZONE_ID = 'your-zone-id'" -ForegroundColor Gray
    Write-Host "  `$env:CF_TOKEN = 'your-api-token'" -ForegroundColor Gray
    Write-Host ""
    
    Write-Host "Option 4: Test with Direct Origin URL" -ForegroundColor Yellow
    Write-Host "  Add this to your hosts file to bypass Cloudflare:" -ForegroundColor White
    Write-Host "  3.226.97.70  scan.unykorn.org" -ForegroundColor Gray
    Write-Host "  (Temporary testing only - revert after confirming)" -ForegroundColor DarkGray
    
} elseif ($cfTitle -eq "Unykorn Mainnet Explorer") {
    Write-Host "=== SUCCESS: CACHE IS FRESH ===" -ForegroundColor Green
    Write-Host ""
    Write-Host "Cloudflare is serving the correct content." -ForegroundColor White
    Write-Host "If you still see old content in your browser:" -ForegroundColor Yellow
    Write-Host "  - Hard refresh: Ctrl+Shift+R or Cmd+Shift+R" -ForegroundColor White
    Write-Host "  - Clear browser cache completely" -ForegroundColor White
    Write-Host "  - Try incognito/private mode" -ForegroundColor White
} else {
    Write-Host "=== WARNING: ORIGIN ISSUE DETECTED ===" -ForegroundColor Red
    Write-Host ""
    Write-Host "Origin is NOT serving correct content." -ForegroundColor Yellow
    Write-Host "Container may need redeployment." -ForegroundColor White
}
