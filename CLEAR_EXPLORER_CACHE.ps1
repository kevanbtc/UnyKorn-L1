# CLEAR_EXPLORER_CACHE.ps1
# Purge Cloudflare edge cache for explorer after deployment updates

Write-Host "=== CLOUDFLARE CACHE PURGE ===" -ForegroundColor Cyan

# Instructions for manual cache purge
Write-Host "`n1. Browser Hard Refresh (Try this first):" -ForegroundColor Yellow
Write-Host "   • Windows/Linux: Ctrl+Shift+R" -ForegroundColor White
Write-Host "   • Mac: Cmd+Shift+R" -ForegroundColor White
Write-Host "   • Alternative: Open https://scan.unykorn.org in incognito/private mode`n"

Write-Host "2. Cloudflare Dashboard Purge:" -ForegroundColor Yellow
Write-Host "   a. Go to: https://dash.cloudflare.com" -ForegroundColor White
Write-Host "   b. Select domain: unykorn.org" -ForegroundColor White
Write-Host "   c. Navigate: Caching → Configuration" -ForegroundColor White
Write-Host "   d. Click: 'Purge Everything' or 'Custom Purge'" -ForegroundColor White
Write-Host "   e. For custom, enter: https://scan.unykorn.org" -ForegroundColor White
Write-Host "   f. Wait 30-60 seconds for edge cache to clear`n"

Write-Host "3. API-Based Purge (requires zone ID and API token):" -ForegroundColor Yellow
Write-Host "   Set environment variables:" -ForegroundColor White
Write-Host "   `$env:CF_ZONE_ID = 'your-zone-id'" -ForegroundColor Gray
Write-Host "   `$env:CF_TOKEN = 'your-api-token'" -ForegroundColor Gray

if ($env:CF_ZONE_ID -and $env:CF_TOKEN) {
    Write-Host "`n   Credentials found. Purging cache..." -ForegroundColor Green
    
    $headers = @{
        "Authorization" = "Bearer $env:CF_TOKEN"
        "Content-Type" = "application/json"
    }
    
    $body = @{
        files = @(
            "https://scan.unykorn.org",
            "https://scan.unykorn.org/index.html"
        )
    } | ConvertTo-Json
    
    try {
        $response = Invoke-RestMethod -Uri "https://api.cloudflare.com/client/v4/zones/$env:CF_ZONE_ID/purge_cache" `
            -Method Post -Headers $headers -Body $body
        
        if ($response.success) {
            Write-Host "   ✓ Cache purged successfully" -ForegroundColor Green
        } else {
            Write-Host "   ✗ Purge failed: $($response.errors)" -ForegroundColor Red
        }
    } catch {
        Write-Host "   ✗ API call failed: $_" -ForegroundColor Red
    }
} else {
    Write-Host "   Skipping API purge (credentials not set)" -ForegroundColor Gray
}

Write-Host "`n=== VALIDATION ===" -ForegroundColor Cyan
Write-Host "After cache clear, verify:" -ForegroundColor Yellow
Write-Host "  • Purple gradient UI visible" -ForegroundColor White
Write-Host "  • 'Unykorn Mainnet Explorer' title" -ForegroundColor White
Write-Host "  • Latest block number updating every 10 seconds" -ForegroundColor White
Write-Host "  • Search functionality works (blocks/transactions/addresses)" -ForegroundColor White
