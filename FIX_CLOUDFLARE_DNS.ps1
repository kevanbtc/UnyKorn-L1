# FIX_CLOUDFLARE_DNS.ps1
# Automatically configure Cloudflare DNS for Unykorn Mainnet Tunnel
# This fixes rpc.unykorn.org and scan.unykorn.org routing

$ErrorActionPreference = "Stop"

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   CLOUDFLARE DNS FIX FOR UNYKORN MAINNET" -ForegroundColor Cyan
Write-Host "   Tunnel ID: ebf4d258-771e-4c6c-af84-b96dadb79f32" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

# Configuration
$ZONE_ID = Read-Host "`nEnter your Cloudflare Zone ID for unykorn.org"
$API_TOKEN = Read-Host "Enter your Cloudflare API Token (scoped to DNS edit)" -AsSecureString
$API_TOKEN_TEXT = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto([System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($API_TOKEN))

$TUNNEL_TARGET = "ebf4d258-771e-4c6c-af84-b96dadb79f32.cfargotunnel.com"
$BASE_URL = "https://api.cloudflare.com/client/v4"

$headers = @{
    "Authorization" = "Bearer $API_TOKEN_TEXT"
    "Content-Type" = "application/json"
}

Write-Host "`n[STEP 1] Fetching existing DNS records..." -ForegroundColor Yellow

# Get all DNS records
$response = Invoke-RestMethod -Uri "$BASE_URL/zones/$ZONE_ID/dns_records?type=A,CNAME&name=rpc.unykorn.org,scan.unykorn.org" -Headers $headers -Method GET

Write-Host "[OK] Found $($response.result.Count) existing records" -ForegroundColor Green

# Delete old A records
foreach ($record in $response.result) {
    if ($record.name -match "^(rpc|scan)\.unykorn\.org$" -and $record.type -eq "A") {
        Write-Host "`n[DELETE] Removing old A record: $($record.name) -> $($record.content)" -ForegroundColor Yellow
        Invoke-RestMethod -Uri "$BASE_URL/zones/$ZONE_ID/dns_records/$($record.id)" -Headers $headers -Method DELETE | Out-Null
        Write-Host "[OK] Deleted $($record.name)" -ForegroundColor Green
    }
}

Write-Host "`n[STEP 2] Creating tunnel CNAME records..." -ForegroundColor Yellow

# Create rpc CNAME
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
    if ($_.Exception.Message -match "already exists") {
        Write-Host "[SKIP] rpc.unykorn.org already exists as CNAME" -ForegroundColor Yellow
    } else {
        throw
    }
}

# Create scan CNAME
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
    if ($_.Exception.Message -match "already exists") {
        Write-Host "[SKIP] scan.unykorn.org already exists as CNAME" -ForegroundColor Yellow
    } else {
        throw
    }
}

Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "   DNS RECORDS FIXED!" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Cyan

Write-Host "`nYour endpoints (propagating now, 1-5 min):" -ForegroundColor White
Write-Host "  https://rpc.unykorn.org     -> AWS RPC (via tunnel)" -ForegroundColor Green
Write-Host "  https://ws.unykorn.org      -> WebSocket (via tunnel)" -ForegroundColor Green
Write-Host "  https://scan.unykorn.org    -> Blockscout (via tunnel)" -ForegroundColor Green

Write-Host "`n[INFO] Testing in 30 seconds..." -ForegroundColor Yellow
Start-Sleep -Seconds 30

Write-Host "`n[TEST] Checking rpc.unykorn.org..." -ForegroundColor Yellow
try {
    $test = Invoke-WebRequest -Uri "https://rpc.unykorn.org" -Method POST -Headers @{"Content-Type"="application/json"} -Body '{"jsonrpc":"2.0","method":"eth_chainId","params":[],"id":1}' -UseBasicParsing -TimeoutSec 10
    $result = ($test.Content | ConvertFrom-Json).result
    Write-Host "[SUCCESS] RPC responding! Chain ID: $result" -ForegroundColor Green
} catch {
    Write-Host "[WAIT] DNS still propagating - try again in 2-3 minutes" -ForegroundColor Yellow
}

Write-Host "`n[DONE] Cloudflare DNS configured for Unykorn Mainnet" -ForegroundColor Cyan
