# Three-Tier Erigon RPC Diagnostic Probe
# Validates Erigon-specific RPC methods for Otterscan compatibility

param(
    [string]$RpcUrl = "https://rpc.unykorn.org",
    [string]$WsUrl = "wss://ws.unykorn.org"
)

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "ERIGON RPC DIAGNOSTIC PROBE" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# TIER 1: Erigon-Specific Method Probe
Write-Host "[TIER 1] Erigon Namespace Probe" -ForegroundColor Yellow
Write-Host "Testing: $RpcUrl`n" -ForegroundColor Gray

$tier1Pass = $false

try {
    Write-Host "  [1/3] erigon_getHeaderByNumber..." -NoNewline
    $body = @{
        jsonrpc = "2.0"
        method = "erigon_getHeaderByNumber"
        params = @("latest")
        id = 1
    } | ConvertTo-Json -Compress

    $response = Invoke-RestMethod -Uri $RpcUrl -Method Post `
        -ContentType 'application/json' -Body $body -TimeoutSec 10

    if ($response.result) {
        Write-Host " PASS" -ForegroundColor Green
        Write-Host "    Block Hash: $($response.result.hash.Substring(0,18))..." -ForegroundColor Gray
        $tier1Pass = $true
    }
    else {
        Write-Host " FAIL" -ForegroundColor Red
        if ($response.error) {
            Write-Host "    Error: $($response.error.message)" -ForegroundColor Red
        }
    }
}
catch {
    Write-Host " ERROR" -ForegroundColor Red
    Write-Host "    $($_.Exception.Message)" -ForegroundColor Red
}

try {
    Write-Host "  [2/3] erigon_forks..." -NoNewline
    $body = @{
        jsonrpc = "2.0"
        method = "erigon_forks"
        params = @()
        id = 2
    } | ConvertTo-Json -Compress

    $response = Invoke-RestMethod -Uri $RpcUrl -Method Post `
        -ContentType 'application/json' -Body $body -TimeoutSec 10

    if ($response.result) {
        Write-Host " PASS" -ForegroundColor Green
        Write-Host "    Detected $($response.result.Count) fork(s)" -ForegroundColor Gray
    }
    else {
        Write-Host " WARN" -ForegroundColor Yellow
    }
}
catch {
    Write-Host " SKIP" -ForegroundColor Yellow
}

try {
    Write-Host "  [3/3] erigon_getLogsByHash..." -NoNewline
    
    # Get latest block first
    $body = @{
        jsonrpc = "2.0"
        method = "eth_getBlockByNumber"
        params = @("latest", $false)
        id = 3
    } | ConvertTo-Json -Compress

    $latestBlock = Invoke-RestMethod -Uri $RpcUrl -Method Post `
        -ContentType 'application/json' -Body $body -TimeoutSec 10

    if ($latestBlock.result.hash) {
        $body = @{
            jsonrpc = "2.0"
            method = "erigon_getLogsByHash"
            params = @($latestBlock.result.hash)
            id = 4
        } | ConvertTo-Json -Compress

        $response = Invoke-RestMethod -Uri $RpcUrl -Method Post `
            -ContentType 'application/json' -Body $body -TimeoutSec 10

        if ($response.result -ne $null) {
            Write-Host " PASS" -ForegroundColor Green
            $tier1Pass = $true
        }
        else {
            Write-Host " WARN" -ForegroundColor Yellow
        }
    }
}
catch {
    Write-Host " SKIP" -ForegroundColor Yellow
}

Write-Host "`n  TIER 1 RESULT: $(if ($tier1Pass) { 'ERIGON NAMESPACE DETECTED' } else { 'NO ERIGON NAMESPACE' })" -ForegroundColor $(if ($tier1Pass) { "Green" } else { "Red" })

# TIER 2: WebSocket Check
Write-Host "`n[TIER 2] WebSocket Endpoint" -ForegroundColor Yellow
Write-Host "Testing: $WsUrl`n" -ForegroundColor Gray

Write-Host "  Note: Full WebSocket test requires wscat" -ForegroundColor Gray
Write-Host "  Install: npm install -g wscat" -ForegroundColor Gray
Write-Host "  Test: wscat -c $WsUrl" -ForegroundColor Gray

# TIER 3: Client Fingerprinting
Write-Host "`n[TIER 3] Client Fingerprinting" -ForegroundColor Yellow
Write-Host "Identifying backend client...`n" -ForegroundColor Gray

$client = "Unknown"
$otterscanCompatible = $false

try {
    Write-Host "  [1/3] web3_clientVersion..." -NoNewline
    $body = @{
        jsonrpc = "2.0"
        method = "web3_clientVersion"
        params = @()
        id = 1
    } | ConvertTo-Json -Compress

    $response = Invoke-RestMethod -Uri $RpcUrl -Method Post `
        -ContentType 'application/json' -Body $body -TimeoutSec 5

    if ($response.result) {
        $clientStr = $response.result
        
        if ($clientStr -like "*Erigon*") {
            $client = "Erigon"
            Write-Host " Erigon" -ForegroundColor Green
        }
        elseif ($clientStr -like "*Besu*") {
            $client = "Besu"
            Write-Host " Besu" -ForegroundColor Yellow
        }
        elseif ($clientStr -like "*Geth*") {
            $client = "Geth"
            Write-Host " Geth" -ForegroundColor Yellow
        }
        else {
            Write-Host " Unknown" -ForegroundColor Gray
        }
        
        Write-Host "    Version: $clientStr" -ForegroundColor Gray
    }
}
catch {
    Write-Host " ERROR" -ForegroundColor Red
}

try {
    Write-Host "  [2/3] eth_chainId..." -NoNewline
    $body = @{
        jsonrpc = "2.0"
        method = "eth_chainId"
        params = @()
        id = 2
    } | ConvertTo-Json -Compress

    $response = Invoke-RestMethod -Uri $RpcUrl -Method Post `
        -ContentType 'application/json' -Body $body -TimeoutSec 5

    if ($response.result) {
        $chainId = [Convert]::ToInt32($response.result, 16)
        Write-Host " $chainId" -ForegroundColor Green
        if ($chainId -eq 1337) {
            Write-Host "    Network: Unykorn Mainnet" -ForegroundColor Gray
        }
    }
}
catch {
    Write-Host " ERROR" -ForegroundColor Red
}

Write-Host "  [3/3] Checking namespaces..." -NoNewline
$namespaces = @("eth", "erigon", "web3", "net")
$available = @()

foreach ($ns in $namespaces) {
    $testMethod = switch ($ns) {
        "eth" { "eth_blockNumber" }
        "erigon" { "erigon_getHeaderByNumber" }
        "web3" { "web3_clientVersion" }
        "net" { "net_version" }
    }

    $body = @{
        jsonrpc = "2.0"
        method = $testMethod
        params = @()
        id = 99
    } | ConvertTo-Json -Compress

    try {
        $response = Invoke-RestMethod -Uri $RpcUrl -Method Post `
            -ContentType 'application/json' -Body $body -TimeoutSec 3 -ErrorAction Stop
        
        if ($response.result) {
            $available += $ns
        }
    }
    catch {
        # Namespace not available
    }
}

Write-Host " Found $($available.Count)" -ForegroundColor Green
Write-Host "    Available: $($available -join ', ')" -ForegroundColor Gray

if ("eth" -in $available -and "erigon" -in $available) {
    $otterscanCompatible = $true
}

Write-Host "`n  TIER 3 RESULT: Client is $client" -ForegroundColor Cyan
Write-Host "  Otterscan Compatible: $(if ($otterscanCompatible) { 'YES' } else { 'NO' })" -ForegroundColor $(if ($otterscanCompatible) { "Green" } else { "Red" })

# FINAL DIAGNOSIS
Write-Host "`n========================================" -ForegroundColor Magenta
Write-Host "FINAL DIAGNOSIS" -ForegroundColor Magenta
Write-Host "========================================`n" -ForegroundColor Magenta

if ($tier1Pass -and $otterscanCompatible) {
    Write-Host "STATUS: FULLY COMPATIBLE" -ForegroundColor Green
    Write-Host "  - Erigon namespace detected" -ForegroundColor Green
    Write-Host "  - All Otterscan requirements met" -ForegroundColor Green
    Write-Host "  - Explorer should work correctly" -ForegroundColor Green
    $recommendation = "OPERATIONAL - No action needed"
}
elseif ($client -eq "Besu") {
    Write-Host "STATUS: WRONG CLIENT (Besu)" -ForegroundColor Yellow
    Write-Host "  - You're running Hyperledger Besu" -ForegroundColor Yellow
    Write-Host "  - Otterscan requires Erigon" -ForegroundColor Yellow
    Write-Host "`nOptions:" -ForegroundColor White
    Write-Host "  1. Deploy Blockscout (Besu-compatible)" -ForegroundColor Cyan
    Write-Host "  2. Switch to Erigon client" -ForegroundColor Cyan
    Write-Host "  3. Use generic explorer" -ForegroundColor Cyan
    $recommendation = "INCOMPATIBLE - Use Blockscout or switch to Erigon"
}
elseif (-not $tier1Pass) {
    Write-Host "STATUS: ERIGON NAMESPACE MISSING" -ForegroundColor Red
    Write-Host "  - rpcdaemon not exposing erigon_* methods" -ForegroundColor Red
    Write-Host "`nFix: Add 'erigon' to --http.api flag" -ForegroundColor Yellow
    Write-Host "  rpcdaemon --http.api=eth,erigon,web3,net ..." -ForegroundColor Cyan
    $recommendation = "MISCONFIGURED - Enable erigon namespace"
}
else {
    Write-Host "STATUS: PARTIAL COMPATIBILITY" -ForegroundColor Yellow
    Write-Host "  - Some features may not work" -ForegroundColor Yellow
    $recommendation = "PARTIAL - Review configuration"
}

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "QUICK REFERENCE" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

Write-Host "Test Commands:" -ForegroundColor White
Write-Host "  Curl probe:" -ForegroundColor Gray
Write-Host "    curl -X POST $RpcUrl -H 'Content-Type: application/json' \" -ForegroundColor DarkGray
Write-Host "      -d '{`"jsonrpc`":`"2.0`",`"method`":`"erigon_getHeaderByNumber`",`"params`":[`"latest`"],`"id`":1}'" -ForegroundColor DarkGray
Write-Host "`n  WebSocket test:" -ForegroundColor Gray
Write-Host "    wscat -c $WsUrl" -ForegroundColor DarkGray
Write-Host "`n  Client version:" -ForegroundColor Gray
Write-Host "    curl -X POST $RpcUrl -H 'Content-Type: application/json' \" -ForegroundColor DarkGray
Write-Host "      -d '{`"jsonrpc`":`"2.0`",`"method`":`"web3_clientVersion`",`"params`":[],`"id`":1}'" -ForegroundColor DarkGray

Write-Host "`nRecommendation: $recommendation" -ForegroundColor Cyan
Write-Host "`n========================================`n" -ForegroundColor Cyan
