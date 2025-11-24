<#
.SYNOPSIS
    Continuous chain health monitor with statistical anomaly detection

.DESCRIPTION
    Monitors block production rate and compares against learned baseline.
    Detects anomalies using statistical model (2-sigma tolerance).
    Writes heartbeat status to chain-heartbeat.json every check cycle.

.PARAMETER RpcUrl
    RPC endpoint URL (default: https://rpc.unykorn.org)

.PARAMETER CheckInterval
    Seconds between health checks (default: 10)

.PARAMETER BaselineFile
    Path to baseline model (default: chain-baseline.json)

.EXAMPLE
    .\scripts\Watch-ChainHealth.ps1
    .\scripts\Watch-ChainHealth.ps1 -CheckInterval 30

.OUTPUTS
    chain-heartbeat.json (updated continuously)

.NOTES
    Run Learn-ChainBaseline.ps1 first to generate baseline model.
    Press Ctrl+C to stop monitoring.
#>

param(
    [string]$RpcUrl = "https://rpc.unykorn.org",
    [int]$CheckInterval = 10,
    [string]$BaselineFile = "chain-baseline.json"
)

$ErrorActionPreference = "Continue"

Write-Host "[>>] Starting chain health monitor..." -ForegroundColor Cyan
Write-Host "    RPC: $RpcUrl" -ForegroundColor Gray
Write-Host "    Check interval: $CheckInterval seconds" -ForegroundColor Gray
Write-Host "    Press Ctrl+C to stop" -ForegroundColor Gray
Write-Host ""

# Load baseline model
if (-not (Test-Path $BaselineFile)) {
    Write-Host "[FAIL] Baseline file not found: $BaselineFile" -ForegroundColor Red
    Write-Host "       Run .\scripts\Learn-ChainBaseline.ps1 first" -ForegroundColor Yellow
    exit 1
}

$baseline = Get-Content $BaselineFile -Raw | ConvertFrom-Json
Write-Host "[OK] Loaded baseline model" -ForegroundColor Green
Write-Host "    Expected: $($baseline.statistics.mean_blocks_per_sec) blocks/sec" -ForegroundColor Gray
Write-Host "    Tolerance: $($baseline.tolerance.lower_bound) - $($baseline.tolerance.upper_bound) blocks/sec" -ForegroundColor Gray
Write-Host ""

# Helper function
function Invoke-RpcCall {
    param($Url, $Method)
    $body = @{jsonrpc = "2.0"; method = $Method; params = @(); id = 1} | ConvertTo-Json
    try {
        $response = Invoke-RestMethod -Uri $Url -Method POST -Body $body -ContentType "application/json" -TimeoutSec 10
        return $response.result
    } catch {
        return $null
    }
}

$checkCount = 0

while ($true) {
    $checkCount++
    $timestamp = Get-Date -Format "o"
    
    # Fetch first block
    $block1Hex = Invoke-RpcCall -Url $RpcUrl -Method "eth_blockNumber"
    
    if (-not $block1Hex) {
        Write-Host "[$timestamp] [CRITICAL] RPC not responding" -ForegroundColor Red
        
        $heartbeat = [PSCustomObject]@{
            timestamp = $timestamp
            check = $checkCount
            status = "CRITICAL"
            reason = "RPC_UNREACHABLE"
            block_height = $null
            blocks_per_sec = $null
        }
        
        $heartbeat | ConvertTo-Json -Depth 3 | Out-File -FilePath "chain-heartbeat.json" -Encoding UTF8
        Start-Sleep -Seconds $CheckInterval
        continue
    }
    
    $block1 = [Convert]::ToInt64($block1Hex, 16)
    Start-Sleep -Seconds $CheckInterval
    
    # Fetch second block
    $block2Hex = Invoke-RpcCall -Url $RpcUrl -Method "eth_blockNumber"
    
    if (-not $block2Hex) {
        Write-Host "[$timestamp] [CRITICAL] RPC not responding" -ForegroundColor Red
        
        $heartbeat = [PSCustomObject]@{
            timestamp = $timestamp
            check = $checkCount
            status = "CRITICAL"
            reason = "RPC_UNREACHABLE"
            block_height = $block1
            blocks_per_sec = $null
        }
        
        $heartbeat | ConvertTo-Json -Depth 3 | Out-File -FilePath "chain-heartbeat.json" -Encoding UTF8
        Start-Sleep -Seconds $CheckInterval
        continue
    }
    
    $block2 = [Convert]::ToInt64($block2Hex, 16)
    $blockDelta = $block2 - $block1
    $blocksPerSec = $blockDelta / $CheckInterval
    
    # Determine status based on statistical model
    $status = "HEALTHY"
    $reason = "NORMAL"
    $color = "Green"
    
    if ($blocksPerSec -lt $baseline.tolerance.lower_bound) {
        $status = "DEGRADED"
        $reason = "BELOW_EXPECTED_RATE"
        $color = "Yellow"
        
        # If significantly below (zero blocks), escalate to CRITICAL
        if ($blockDelta -eq 0) {
            $status = "CRITICAL"
            $reason = "NO_BLOCKS_PRODUCED"
            $color = "Red"
        }
    } elseif ($blocksPerSec -gt $baseline.tolerance.upper_bound) {
        $status = "ANOMALY"
        $reason = "ABOVE_EXPECTED_RATE"
        $color = "Yellow"
    }
    
    # Calculate deviation
    $deviation = [math]::Abs($blocksPerSec - $baseline.statistics.mean_blocks_per_sec)
    $deviationPercent = [math]::Round(($deviation / $baseline.statistics.mean_blocks_per_sec) * 100, 1)
    
    # Build heartbeat
    $heartbeat = [PSCustomObject]@{
        timestamp = $timestamp
        check = $checkCount
        status = $status
        reason = $reason
        block_height = $block2
        block_delta = $blockDelta
        blocks_per_sec = [math]::Round($blocksPerSec, 4)
        expected_rate = $baseline.statistics.mean_blocks_per_sec
        deviation_percent = $deviationPercent
        within_tolerance = ($blocksPerSec -ge $baseline.tolerance.lower_bound -and $blocksPerSec -le $baseline.tolerance.upper_bound)
    }
    
    # Write to file
    $heartbeat | ConvertTo-Json -Depth 3 | Out-File -FilePath "chain-heartbeat.json" -Encoding UTF8
    
    # Console output
    $statusDisplay = "[$timestamp] Check #$checkCount`: $status"
    Write-Host $statusDisplay -ForegroundColor $color -NoNewline
    Write-Host " | Block: $block2 | Rate: $([math]::Round($blocksPerSec, 3)) blocks/sec " -ForegroundColor Gray -NoNewline
    
    if ($status -ne "HEALTHY") {
        Write-Host "($reason)" -ForegroundColor $color
    } else {
        Write-Host ""
    }
}
