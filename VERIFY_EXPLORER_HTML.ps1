<#
.SYNOPSIS
  VERIFY_EXPLORER_HTML.ps1 – Verifies Unykorn explorer HTML, cache headers, and RPC/CORS health.

.DESCRIPTION
  - Fetches explorer HTML and validates core markers (title, ethers.js presence, RPC reference).
  - Captures Cloudflare and HTTP cache signals (CF-Cache-Status, Cache-Control, ETag, Last-Modified, Age).
  - Probes RPC for block height and CORS behavior with Origin=scan.unykorn.org.
  - Emits a concise summary and fails fast on critical mismatches.

.PARAMETER Url
  Explorer base URL (default: https://scan.unykorn.org)

.PARAMETER Rpc
  Public RPC endpoint (default: https://rpc.unykorn.org)

.PARAMETER ExpectedTitle
  Expected <title> value (default: "Unykorn Mainnet Explorer")

.EXITS
  0 – All critical checks pass
  1 – Explorer HTML unreachable or HTTP error
  2 – Title mismatch
  3 – RPC reference or ethers.js markers missing
  4 – RPC probe failed or unexpected response
  5 – CORS not permitting Origin
#>

param(
  [string]$Url = "https://scan.unykorn.org",
  [string]$Rpc = "https://rpc.unykorn.org",
  [string]$ExpectedTitle = "Unykorn Mainnet Explorer",
  [int]$TimeoutSec = 15
)

function Write-Info($msg)  { Write-Host $msg -ForegroundColor Cyan }
function Write-OK($msg)    { Write-Host $msg -ForegroundColor Green }
function Write-Warn($msg)  { Write-Host $msg -ForegroundColor Yellow }
function Write-Err($msg)   { Write-Host $msg -ForegroundColor Red }

$ErrorActionPreference = "Stop"

Write-Info "=== VERIFY EXPLORER HTML & RPC ==="
Write-Host "Explorer: $Url" -ForegroundColor Gray
Write-Host "RPC     : $Rpc" -ForegroundColor Gray
Write-Host ""

# 1) Fetch Explorer HTML
try {
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  $resp = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec $TimeoutSec
  $sw.Stop()
} catch {
  Write-Err "Explorer fetch failed: $($_.Exception.Message)"
  exit 1
}

Write-OK ("Explorer HTTP {0} in {1} ms" -f $resp.StatusCode, $sw.ElapsedMilliseconds)
$headers = $resp.Headers
$content = $resp.Content
Write-Host ""

# 1a) Title check
$titleMatch = [regex]::Match($content, "<title>\s*(?<t>[^<]+)\s*</title>", "IgnoreCase")
if (-not $titleMatch.Success) {
  Write-Warn "No <title> tag found in HTML."
  $titleOk = $false
} else {
  $actualTitle = $titleMatch.Groups["t"].Value.Trim()
  if ($actualTitle -ne $ExpectedTitle) {
    Write-Err "Title mismatch. Expected: '$ExpectedTitle' | Actual: '$actualTitle'"
    $titleOk = $false
  } else {
    Write-OK "Title OK: '$actualTitle'"
    $titleOk = $true
  }
}

# 1b) Key markers in HTML (ethers.js, RPC reference, gradient marker [best-effort])
$markerEthers = ($content -match "(ethers\.js|from\s+`"ethers`"|window\.ethers)")
$markerRpcRef = ($content -match [regex]::Escape($Rpc)) -or ($content -match "rpc\.unykorn\.org")
# Attempt to detect gradient styles (best effort—non-fatal)
$markerGradient = ($content -match "(linear-gradient|gradient|purple)")

if ($markerEthers) { Write-OK "Marker: ethers.js reference present." } else { Write-Warn "Marker: ethers.js reference NOT found."; }
if ($markerRpcRef) { Write-OK "Marker: RPC reference present." }     else { Write-Warn "Marker: RPC reference NOT found."; }
if ($markerGradient) { Write-OK "UI hint: gradient/purple marker present (best-effort)." } else { Write-Host "UI hint: gradient marker not detected (non-fatal)." -ForegroundColor DarkGray }

if (-not $markerEthers -or -not $markerRpcRef) {
  Write-Err "Critical markers missing (ethers.js and/or RPC reference)."
  $markerCriticalOk = $false
} else {
  $markerCriticalOk = $true
}

Write-Host ""

# 2) Cache header inspection (non-fatal signals, useful for troubleshooting)
$cfCacheStatus = $headers["CF-Cache-Status"]
$cacheControl  = $headers["Cache-Control"]
$etag          = $headers["ETag"]
$lastModified  = $headers["Last-Modified"]
$age           = $headers["Age"]

Write-Info "=== Cache/Edge Signals ==="
Write-Host ("CF-Cache-Status : {0}" -f $(if ($cfCacheStatus) { $cfCacheStatus } else { "N/A" }))
Write-Host ("Cache-Control   : {0}" -f $(if ($cacheControl) { $cacheControl } else { "N/A" }))
Write-Host ("ETag            : {0}" -f $(if ($etag) { $etag } else { "N/A" }))
Write-Host ("Last-Modified   : {0}" -f $(if ($lastModified) { $lastModified } else { "N/A" }))
Write-Host ("Age             : {0}" -f $(if ($age) { $age } else { "N/A" }))
Write-Host ""

# 3) RPC health probe (eth_blockNumber)
Write-Info "=== RPC Health Probe ==="
$rpcHeaders = @{ "Content-Type" = "application/json" }
$rpcBody = '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}'

try {
  $rpcResp = Invoke-RestMethod -Uri $Rpc -Method Post -Headers $rpcHeaders -Body $rpcBody -TimeoutSec $TimeoutSec
  if ($rpcResp.result) {
    $blockHex = $rpcResp.result
    $blockDec = [Convert]::ToInt32($blockHex, 16)
    Write-OK ("RPC responding: Block {0} (hex: {1})" -f $blockDec, $blockHex)
    $rpcOk = $true
  } else {
    Write-Warn "RPC response missing 'result' field."
    $rpcOk = $false
  }
} catch {
  Write-Err "RPC probe failed: $($_.Exception.Message)"
  $rpcOk = $false
}
Write-Host ""

# 4) CORS validation (with Origin header)
Write-Info "=== CORS Validation ==="
$corsHeaders = @{
  "Content-Type" = "application/json"
  "Origin" = $Url
}

try {
  $corsResp = Invoke-WebRequest -Uri $Rpc -Method Post -Headers $corsHeaders -Body $rpcBody -UseBasicParsing -TimeoutSec $TimeoutSec
  $corsHeader = $corsResp.Headers["Access-Control-Allow-Origin"]
  
  if ($corsHeader) {
    if ($corsHeader -eq $Url -or $corsHeader -eq "*") {
      Write-OK ("CORS OK: Access-Control-Allow-Origin = '{0}'" -f $corsHeader)
      $corsOk = $true
    } else {
      Write-Warn ("CORS mismatch: Expected '{0}' or '*', got '{1}'" -f $Url, $corsHeader)
      $corsOk = $false
    }
  } else {
    Write-Warn "No Access-Control-Allow-Origin header found."
    $corsOk = $false
  }
} catch {
  Write-Err "CORS probe failed: $($_.Exception.Message)"
  $corsOk = $false
}
Write-Host ""

# 5) Container verification (direct check on origin)
Write-Info "=== Container State Verification ==="
$sshKey = "C:\Users\Kevan\donk x\donkx-fastrun.pem"
$sshHost = "ubuntu@3.226.97.70"

try {
  $containerStatus = ssh -o StrictHostKeyChecking=no -i $sshKey $sshHost "sudo docker ps --filter name=explorer --format '{{.Status}}' 2>&1"
  if ($LASTEXITCODE -eq 0 -and $containerStatus) {
    Write-OK ("Container status: {0}" -f $containerStatus.Trim())
    $containerOk = $true
  } else {
    Write-Warn "Container check failed or not found."
    $containerOk = $false
  }
} catch {
  Write-Warn "Unable to verify container: $($_.Exception.Message)"
  $containerOk = $false
}
Write-Host ""

# 6) Final summary and exit code determination
Write-Info "=== SUMMARY ==="
$checks = @{
  "Explorer HTTP" = ($resp.StatusCode -eq 200)
  "Title Match" = $titleOk
  "Critical Markers" = $markerCriticalOk
  "RPC Health" = $rpcOk
  "CORS Config" = $corsOk
  "Container Running" = $containerOk
}

$allPassed = $true
foreach ($check in $checks.GetEnumerator()) {
  $status = if ($check.Value) { "[PASS]" } else { "[FAIL]"; $allPassed = $false }
  $color = if ($check.Value) { "Green" } else { "Red" }
  Write-Host ("{0,-20} {1}" -f $check.Key, $status) -ForegroundColor $color
}

Write-Host ""

if ($allPassed) {
  Write-OK "=== ALL CHECKS PASSED ==="
  Write-Host ""
  Write-Host "If you're still seeing old content:" -ForegroundColor Yellow
  Write-Host "  1. Hard refresh: Ctrl+Shift+R (Windows) or Cmd+Shift+R (Mac)" -ForegroundColor White
  Write-Host "  2. Clear browser cache completely" -ForegroundColor White
  Write-Host "  3. Try incognito/private browsing mode" -ForegroundColor White
  Write-Host "  4. Wait 5-10 minutes for Cloudflare TTL to expire" -ForegroundColor White
  exit 0
} else {
  Write-Err "=== SOME CHECKS FAILED ==="
  
  # Exit with specific code based on failure type
  if (-not $titleOk) { exit 2 }
  if (-not $markerCriticalOk) { exit 3 }
  if (-not $rpcOk) { exit 4 }
  if (-not $corsOk) { exit 5 }
  
  exit 1
}
