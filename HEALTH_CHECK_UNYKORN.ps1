# UNYKORN MAINNET HEALTH MONITOR
# Comprehensive health check for entire Unykorn infrastructure

param(
    [string]$RpcUrl = "https://rpc.unykorn.org",
    [string]$WsUrl = "https://ws.unykorn.org",
    [string]$ExplorerUrl = "https://scan.unykorn.org",
    [string]$ValidatorIP = "3.226.97.70",
    [switch]$Detailed
)

$ErrorActionPreference = "SilentlyContinue"

Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "   UNYKORN MAINNET HEALTH CHECK" -ForegroundColor Cyan
Write-Host "   $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Gray
Write-Host "============================================================`n" -ForegroundColor Cyan

$healthScore = 0
$maxScore = 8

# Helper function
function Invoke-RpcCall {
    param($Url, $Method, $Params = @())
    $body = @{jsonrpc = "2.0"; method = $Method; params = $Params; id = 1} | ConvertTo-Json
    try {
        $response = Invoke-RestMethod -Uri $Url -Method POST -Body $body -ContentType "application/json" -TimeoutSec 10
        return $response.result
    } catch { return $null }
}

# 1. RPC Endpoint
Write-Host "[1/8] RPC Endpoint..." -ForegroundColor Yellow
$blockNumber = Invoke-RpcCall -Url $RpcUrl -Method "eth_blockNumber"
if ($blockNumber) {
    $blockDecimal = [Convert]::ToInt64($blockNumber, 16)
    Write-Host "  ✅ RPC responding - Block: $blockDecimal" -ForegroundColor Green
    $healthScore++
} else {
    Write-Host "  ❌ RPC not responding" -ForegroundColor Red
}

# 2. Chain ID
Write-Host "`n[2/8] Chain ID..." -ForegroundColor Yellow
$chainId = Invoke-RpcCall -Url $RpcUrl -Method "eth_chainId"
if ($chainId) {
    $chainDecimal = [Convert]::ToInt64($chainId, 16)
    if ($chainDecimal -eq 1337) {
        Write-Host "  ✅ Chain ID: 1337 (correct)" -ForegroundColor Green
        $healthScore++
    } else {
        Write-Host "  ⚠️ Chain ID: $chainDecimal (expected 1337)" -ForegroundColor Yellow
    }
} else {
    Write-Host "  ❌ Could not retrieve chain ID" -ForegroundColor Red
}

# 3. Peer count
Write-Host "`n[3/8] Network peers..." -ForegroundColor Yellow
$peerCount = Invoke-RpcCall -Url $RpcUrl -Method "net_peerCount"
if ($peerCount) {
    $peerDecimal = [Convert]::ToInt64($peerCount, 16)
    Write-Host "  ✅ Peer count: $peerDecimal" -ForegroundColor Green
    if ($peerDecimal -eq 0) {
        Write-Host "     ⚠️ Warning: No peers (single validator mode)" -ForegroundColor Yellow
    }
    $healthScore++
} else {
    Write-Host "  ❌ Could not retrieve peer count" -ForegroundColor Red
}

# 4. Validator list
Write-Host "`n[4/8] Validator consensus..." -ForegroundColor Yellow
$validators = Invoke-RpcCall -Url $RpcUrl -Method "qbft_getValidatorsByBlockNumber" -Params @("latest")
if ($validators) {
    $validatorCount = $validators.Count
    Write-Host "  ✅ Active validators: $validatorCount" -ForegroundColor Green
    $healthScore++
} else {
    Write-Host "  ❌ Could not retrieve validator list" -ForegroundColor Red
}

# 5. Block production
Write-Host "`n[5/8] Block production..." -ForegroundColor Yellow
$block1 = Invoke-RpcCall -Url $RpcUrl -Method "eth_blockNumber"
Start-Sleep -Seconds 5
$block2 = Invoke-RpcCall -Url $RpcUrl -Method "eth_blockNumber"
if ($block1 -and $block2) {
    $num1 = [Convert]::ToInt64($block1, 16)
    $num2 = [Convert]::ToInt64($block2, 16)
    $diff = $num2 - $num1
    if ($diff -gt 0) {
        Write-Host "  ✅ Blocks being produced ($diff in 5s)" -ForegroundColor Green
        $healthScore++
    } else {
        Write-Host "  ⚠️ No new blocks in 5 seconds" -ForegroundColor Yellow
    }
} else {
    Write-Host "  ❌ Could not check block production" -ForegroundColor Red
}

# 6. WebSocket
Write-Host "`n[6/8] WebSocket endpoint..." -ForegroundColor Yellow
try {
    $wsTest = Invoke-WebRequest -Uri $WsUrl -TimeoutSec 10 -ErrorAction Stop
    Write-Host "  ✅ WebSocket responding" -ForegroundColor Green
    $healthScore++
} catch {
    Write-Host "  ❌ WebSocket not responding" -ForegroundColor Red
}

# 7. Explorer
Write-Host "`n[7/8] Block explorer..." -ForegroundColor Yellow
try {
    $explorerTest = Invoke-WebRequest -Uri $ExplorerUrl -TimeoutSec 15 -ErrorAction Stop
    Write-Host "  ✅ Explorer responding" -ForegroundColor Green
    $healthScore++
} catch {
    Write-Host "  ❌ Explorer not responding" -ForegroundColor Red
}

# 8. Validator host
Write-Host "`n[8/8] Validator host..." -ForegroundColor Yellow
try {
    $validatorRpc = Invoke-WebRequest -Uri "http://${ValidatorIP}:8545" -Method POST -Body '{"jsonrpc":"2.0","method":"eth_blockNumber","id":1}' -TimeoutSec 10 -ErrorAction Stop
    Write-Host "  ✅ Validator RPC accessible" -ForegroundColor Green
    $healthScore++
} catch {
    Write-Host "  ⚠️ Cannot reach validator directly" -ForegroundColor Yellow
}

# 9. Test Suite Status
Write-Host "`n[9/9] Test suite status..." -ForegroundColor Yellow
if (Test-Path "test-status.json") {
    try {
        $testStatus = Get-Content "test-status.json" -Raw | ConvertFrom-Json
        Write-Host "  ✅ Test status available" -ForegroundColor Green
        Write-Host "     Status:   $($testStatus.status)" -ForegroundColor $(if ($testStatus.status -eq "PRODUCTION_READY") { "Green" } else { "Yellow" })
        Write-Host "     Passing:  $($testStatus.stats.passing)" -ForegroundColor Green
        Write-Host "     Pending:  $($testStatus.stats.pending)" -ForegroundColor Yellow
        Write-Host "     Failing:  $($testStatus.stats.failing)" -ForegroundColor $(if ($testStatus.stats.failing -eq 0) { "Green" } else { "Red" })
        Write-Host "     Pass Rate: $($testStatus.stats.passRate)" -ForegroundColor $(if ($testStatus.stats.failing -eq 0) { "Green" } else { "Yellow" })
        Write-Host "     Duration:  $($testStatus.duration)" -ForegroundColor Gray
        Write-Host "     Last Run:  $([DateTime]::Parse($testStatus.timestamp).ToString('yyyy-MM-dd HH:mm:ss'))" -ForegroundColor Gray
        if ($testStatus.stats.failing -eq 0) { $healthScore++ }
    } catch {
        Write-Host "  ⚠️ Test status file corrupted" -ForegroundColor Yellow
    }
} else {
    Write-Host "  ⚠️ No test status (run .\scripts\Generate-TestStatus.ps1)" -ForegroundColor Yellow
}

# Update max score
$maxScore = 9

# Summary
Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "   HEALTH SCORE: $healthScore / $maxScore" -ForegroundColor Cyan
Write-Host "============================================================`n" -ForegroundColor Cyan

if ($healthScore -eq $maxScore) {
    Write-Host "🎉 All systems operational!" -ForegroundColor Green
    $status = "HEALTHY"
} elseif ($healthScore -ge 7) {
    Write-Host "✅ Core systems operational" -ForegroundColor Yellow
    $status = "DEGRADED"
} else {
    Write-Host "❌ Critical failures detected" -ForegroundColor Red
    $status = "CRITICAL"
}

Write-Host "`nStatus: $status`n" -ForegroundColor $(if ($status -eq "HEALTHY") { "Green" } else { "Red" })

# Return exit code
if ($status -eq "HEALTHY") { exit 0 } else { exit 1 }
