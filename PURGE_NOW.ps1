$token = "V9MUX5dwh6n05altpBKzTKjPm23CRZuzVN1xi2rX"

Write-Host "=== PURGING CLOUDFLARE CACHE ===" -ForegroundColor Cyan

$headers = @{
    "Authorization" = "Bearer $token"
    "Content-Type" = "application/json"
}

# Step 1: Get zone ID
Write-Host ""
Write-Host "1. Getting zone ID..." -ForegroundColor Yellow
$zonesUrl = "https://api.cloudflare.com/client/v4/zones?name=unykorn.org"
$zonesResp = Invoke-RestMethod -Uri $zonesUrl -Headers $headers -Method Get

if ($zonesResp.result -and $zonesResp.result.Count -gt 0) {
    $zoneId = $zonesResp.result[0].id
    $zoneName = $zonesResp.result[0].name
    Write-Host "   Found: $zoneName (ID: $zoneId)" -ForegroundColor Green
} else {
    Write-Host "   ERROR: Zone not found!" -ForegroundColor Red
    exit 1
}

# Step 2: Purge cache
Write-Host ""
Write-Host "2. Purging cache..." -ForegroundColor Yellow
$purgeUrl = "https://api.cloudflare.com/client/v4/zones/$zoneId/purge_cache"
$purgeBody = @{
    files = @(
        "https://scan.unykorn.org/",
        "https://scan.unykorn.org/index.html"
    )
} | ConvertTo-Json

$purgeResp = Invoke-RestMethod -Uri $purgeUrl -Headers $headers -Method Post -Body $purgeBody

if ($purgeResp.success) {
    Write-Host "   Cache purged!" -ForegroundColor Green
} else {
    Write-Host "   Purge failed!" -ForegroundColor Red
    Write-Host ($purgeResp | ConvertTo-Json)
    exit 1
}

# Step 3: Wait and verify
Write-Host ""
Write-Host "3. Waiting 15 seconds for edge propagation..." -ForegroundColor Yellow
Start-Sleep -Seconds 15

Write-Host ""
Write-Host "4. Verifying..." -ForegroundColor Yellow
$testResp = Invoke-WebRequest -Uri "https://scan.unykorn.org" -UseBasicParsing
$pattern = '<title>([^<]+)</title>'
if ($testResp.Content -match $pattern) {
    $title = $matches[1]
} else {
    $title = "NOT FOUND"
}
$cfStatus = $testResp.Headers['CF-Cache-Status']

$titleColor = if ($title -eq "Unykorn Mainnet Explorer") {"Green"} else {"Red"}
Write-Host "   Title: $title" -ForegroundColor $titleColor
Write-Host "   CF-Cache-Status: $cfStatus" -ForegroundColor Gray

Write-Host ""
if ($title -eq "Unykorn Mainnet Explorer") {
    Write-Host "=== SUCCESS! ===" -ForegroundColor Green
    Write-Host "Explorer is now live at https://scan.unykorn.org" -ForegroundColor White
    Write-Host ""
    Write-Host "If you still see old content in your browser:" -ForegroundColor Yellow
    Write-Host "  - Hard refresh: Ctrl+Shift+R" -ForegroundColor White
    Write-Host "  - Clear browser cache" -ForegroundColor White
} else {
    Write-Host "=== CACHE STILL STALE ===" -ForegroundColor Yellow
    Write-Host "Wait another 30-60 seconds for global edge propagation" -ForegroundColor White
    Write-Host "Then hard refresh browser with Ctrl+Shift+R" -ForegroundColor White
}
