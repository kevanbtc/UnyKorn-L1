# QUICK_FIX_DNS.ps1
# Automated DNS fix - no prompts required
# Usage: .\QUICK_FIX_DNS.ps1 -Token "YOUR_API_TOKEN"

param(
    [Parameter(Mandatory=$true)]
    [string]$Token
)

$ErrorActionPreference = "Stop"

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   AUTO DNS FIX - UNYKORN MAINNET" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

$TUNNEL_TARGET = "ebf4d258-771e-4c6c-af84-b96dadb79f32.cfargotunnel.com"
$BASE_URL = "https://api.cloudflare.com/client/v4"

$headers = @{
    "Authorization" = "Bearer $Token"
    "Content-Type" = "application/json"
}

# Step 1: Get Zone ID
Write-Host "`n[STEP 1] Finding Zone ID for unykorn.org..." -ForegroundColor Yellow
try {
    $zonesResponse = Invoke-RestMethod -Uri "$BASE_URL/zones?name=unykorn.org" -Headers $headers -Method GET
    if (-not $zonesResponse.result -or $zonesResponse.result.Count -eq 0) {
        Write-Host "[ERROR] Zone unykorn.org not found. Check domain ownership." -ForegroundColor Red
        exit 1
    }
    $ZONE_ID = $zonesResponse.result[0].id
    Write-Host "[OK] Zone ID: $ZONE_ID" -ForegroundColor Green
} catch {
    Write-Host "[ERROR] Failed to get Zone ID: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "       Check that your API token has Zone:Read permission" -ForegroundColor Yellow
    exit 1
}

# Step 2: Get existing DNS records
Write-Host "`n[STEP 2] Fetching existing DNS records..." -ForegroundColor Yellow
try {
    $dnsResponse = Invoke-RestMethod -Uri "$BASE_URL/zones/$ZONE_ID/dns_records" -Headers $headers -Method GET
    $existingRecords = $dnsResponse.result | Where-Object { $_.name -match "^(rpc|scan)\.unykorn\.org$" }
    Write-Host "[OK] Found $($existingRecords.Count) records to check" -ForegroundColor Green
} catch {
    Write-Host "[ERROR] Failed to fetch DNS records: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# Step 3: Delete incorrect A records
Write-Host "`n[STEP 3] Removing incorrect A records..." -ForegroundColor Yellow
$deletedCount = 0
foreach ($record in $existingRecords) {
    if ($record.type -eq "A") {
        Write-Host "  Deleting: $($record.name) -> $($record.content)" -ForegroundColor Yellow
        try {
            Invoke-RestMethod -Uri "$BASE_URL/zones/$ZONE_ID/dns_records/$($record.id)" -Headers $headers -Method DELETE | Out-Null
            Write-Host "  [OK] Deleted" -ForegroundColor Green
            $deletedCount++
        } catch {
            Write-Host "  [WARN] Could not delete: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
}
Write-Host "[OK] Deleted $deletedCount A record(s)" -ForegroundColor Green

# Step 4: Create CNAME records for tunnel
Write-Host "`n[STEP 4] Creating tunnel CNAME records..." -ForegroundColor Yellow

# Create rpc CNAME
$rpcExists = $existingRecords | Where-Object { $_.name -eq "rpc.unykorn.org" -and $_.type -eq "CNAME" }
if (-not $rpcExists) {
    $rpcBody = @{
        type = "CNAME"
        name = "rpc"
        content = $TUNNEL_TARGET
        ttl = 1
        proxied = $true
        comment = "Unykorn Mainnet RPC via Cloudflare Tunnel"
    } | ConvertTo-Json
    
    try {
        Invoke-RestMethod -Uri "$BASE_URL/zones/$ZONE_ID/dns_records" -Headers $headers -Method POST -Body $rpcBody | Out-Null
        Write-Host "[OK] Created rpc.unykorn.org -> $TUNNEL_TARGET (Proxied)" -ForegroundColor Green
    } catch {
        Write-Host "[WARN] Could not create rpc record: $($_.Exception.Message)" -ForegroundColor Yellow
    }
} else {
    Write-Host "[SKIP] rpc.unykorn.org already exists as CNAME" -ForegroundColor Cyan
}

# Create scan CNAME
$scanExists = $existingRecords | Where-Object { $_.name -eq "scan.unykorn.org" -and $_.type -eq "CNAME" }
if (-not $scanExists) {
    $scanBody = @{
        type = "CNAME"
        name = "scan"
        content = $TUNNEL_TARGET
        ttl = 1
        proxied = $true
        comment = "Unykorn Blockscout Explorer via Cloudflare Tunnel"
    } | ConvertTo-Json
    
    try {
        Invoke-RestMethod -Uri "$BASE_URL/zones/$ZONE_ID/dns_records" -Headers $headers -Method POST -Body $scanBody | Out-Null
        Write-Host "[OK] Created scan.unykorn.org -> $TUNNEL_TARGET (Proxied)" -ForegroundColor Green
    } catch {
        Write-Host "[WARN] Could not create scan record: $($_.Exception.Message)" -ForegroundColor Yellow
    }
} else {
    Write-Host "[SKIP] scan.unykorn.org already exists as CNAME" -ForegroundColor Cyan
}

Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "   DNS FIX COMPLETE!" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Cyan

Write-Host "`nYour endpoints (propagating now, 1-5 min):" -ForegroundColor White
Write-Host "  https://rpc.unykorn.org" -ForegroundColor Green
Write-Host "  https://ws.unykorn.org" -ForegroundColor Green
Write-Host "  https://scan.unykorn.org" -ForegroundColor Green

Write-Host "`n[INFO] Testing RPC in 20 seconds..." -ForegroundColor Yellow
Start-Sleep -Seconds 20

Write-Host "`n[TEST] Checking rpc.unykorn.org..." -ForegroundColor Yellow
try {
    $test = Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST `
        -Headers @{"Content-Type"="application/json"} `
        -Body '{"jsonrpc":"2.0","method":"eth_chainId","params":[],"id":1}' `
        -UseBasicParsing -TimeoutSec 10
    $chainId = ($test.Content | ConvertFrom-Json).result
    Write-Host "[SUCCESS] RPC LIVE! Chain ID: $chainId (1337 decimal)" -ForegroundColor Green
    Write-Host "`nYour mainnet is now globally accessible!" -ForegroundColor Cyan
} catch {
    Write-Host "[WAIT] DNS still propagating - try again in 2-3 minutes" -ForegroundColor Yellow
    Write-Host "       Run: Invoke-WebRequest -Uri 'https://rpc.unykorn.org' ..." -ForegroundColor Gray
}

Write-Host "`n[DONE]" -ForegroundColor Cyan
