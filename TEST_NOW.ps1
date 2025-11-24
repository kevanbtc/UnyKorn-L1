$resp = Invoke-WebRequest -Uri "https://scan.unykorn.org" -UseBasicParsing
$pattern = '<title>([^<]+)</title>'
if ($resp.Content -match $pattern) {
    $title = $matches[1]
    Write-Host "Public Title: $title" -ForegroundColor $(if ($title -eq "Unykorn Mainnet Explorer") {"Green"} else {"Yellow"})
} else {
    Write-Host "No title found" -ForegroundColor Red
}
