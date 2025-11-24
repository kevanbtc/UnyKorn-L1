<#
.SYNOPSIS
    Unified system dashboard for Unykorn infrastructure
.DESCRIPTION
    Reads all diagnostic JSON files (test-status, contract-status, chain-heartbeat)
    and displays a unified view of system health. Pure read-only consumer.
.EXAMPLE
    .\scripts\Show-SystemDashboard.ps1
.EXAMPLE
    .\scripts\Show-SystemDashboard.ps1 -Refresh -Detailed
.NOTES
    Run diagnostic scripts first:
    - .\scripts\Generate-TestStatus.ps1
    - .\scripts\Generate-ContractStatus.ps1
    - .\scripts\Watch-ChainHealth.ps1
#>

param(
    [switch]$Detailed,
    [switch]$Refresh
)

$ErrorActionPreference = "SilentlyContinue"

if ($Refresh) {
    Write-Host "[>>] Refreshing diagnostics..." -ForegroundColor Cyan
    & ".\scripts\Generate-TestStatus.ps1"
    & ".\scripts\Generate-ContractStatus.ps1"
    Write-Host ""
}

Clear-Host

Write-Host "`n===================================================================================" -ForegroundColor Cyan
Write-Host "                          UNYKORN SYSTEM DASHBOARD                               " -ForegroundColor Cyan
Write-Host "                            $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')                            " -ForegroundColor Cyan
Write-Host "===================================================================================" -ForegroundColor Cyan
Write-Host ""

$overallStatus = "HEALTHY"

# Test Suite Status
Write-Host "[TEST SUITE STATUS]" -ForegroundColor Yellow
if (Test-Path "test-status.json") {
    $tests = Get-Content "test-status.json" -Raw | ConvertFrom-Json
    $statusColor = if ($tests.status -eq "PRODUCTION_READY") { "Green" } else { "Red" }
    
    Write-Host "  Status:      " -NoNewline -ForegroundColor Gray
    Write-Host $tests.status -ForegroundColor $statusColor
    
    Write-Host "  Pass Rate:   " -NoNewline -ForegroundColor Gray
    Write-Host $tests.stats.passRate -ForegroundColor $(if ($tests.stats.failing -eq 0) { "Green" } else { "Yellow" })
    
    Write-Host "  Tests:       " -NoNewline -ForegroundColor Gray
    Write-Host "$($tests.stats.passing) passing, " -NoNewline -ForegroundColor Green
    Write-Host "$($tests.stats.pending) pending, " -NoNewline -ForegroundColor Yellow
    Write-Host "$($tests.stats.failing) failing" -ForegroundColor $(if ($tests.stats.failing -eq 0) { "Green" } else { "Red" })
    
    Write-Host "  Duration:    " -NoNewline -ForegroundColor Gray
    Write-Host $tests.duration -ForegroundColor Gray
    
    Write-Host "  Last Run:    " -NoNewline -ForegroundColor Gray
    Write-Host ([DateTime]::Parse($tests.timestamp).ToString("yyyy-MM-dd HH:mm:ss")) -ForegroundColor Gray
    
    if ($Detailed) {
        Write-Host ""
        Write-Host "  Phase 2 RWA:    " -NoNewline -ForegroundColor Gray
        Write-Host $tests.phase2_rwa.status -ForegroundColor Green
        Write-Host "  Phase 3 Bridge: " -NoNewline -ForegroundColor Gray
        Write-Host $tests.phase3_bridge.status -ForegroundColor Yellow
    }
    
    if ($tests.stats.failing -gt 0) { $overallStatus = "DEGRADED" }
} else {
    Write-Host "  No test status available" -ForegroundColor Yellow
    Write-Host "  Run: .\scripts\Generate-TestStatus.ps1" -ForegroundColor Gray
    $overallStatus = "UNKNOWN"
}
Write-Host ""

# Contract Status
Write-Host "[CONTRACT STATUS]" -ForegroundColor Magenta
if (Test-Path "contract-status.json") {
    $contracts = Get-Content "contract-status.json" -Raw | ConvertFrom-Json
    
    Write-Host "  Network:     " -NoNewline -ForegroundColor Gray
    Write-Host $contracts.network -ForegroundColor Cyan
    
    Write-Host "  RPC:         " -NoNewline -ForegroundColor Gray
    Write-Host $contracts.rpc -ForegroundColor Gray
    
    Write-Host "  Total:       " -NoNewline -ForegroundColor Gray
    Write-Host "$($contracts.total) contracts" -ForegroundColor Cyan
    
    Write-Host "  Active:      " -NoNewline -ForegroundColor Gray
    Write-Host "$($contracts.active) deployed" -ForegroundColor Green
    
    if ($Detailed -and $contracts.contracts) {
        Write-Host ""
        Write-Host "  Deployed Contracts:" -ForegroundColor Gray
        foreach ($contract in $contracts.contracts) {
            $shortAddr = "$($contract.address.Substring(0,6))...$($contract.address.Substring($contract.address.Length-4))"
            Write-Host "    $($contract.name.PadRight(25)) $($shortAddr.PadRight(15)) $($contract.status)" -ForegroundColor Cyan
        }
    }
} else {
    Write-Host "  No contract status available" -ForegroundColor Yellow
    Write-Host "  Run: .\scripts\Generate-ContractStatus.ps1" -ForegroundColor Gray
}
Write-Host ""

# Chain Health Status
Write-Host "[CHAIN HEALTH STATUS]" -ForegroundColor Green
if (Test-Path "chain-heartbeat.json") {
    $heartbeat = Get-Content "chain-heartbeat.json" -Raw | ConvertFrom-Json
    
    $statusColor = switch ($heartbeat.status) {
        "HEALTHY" { "Green" }
        "DEGRADED" { "Yellow" }
        "ANOMALY" { "Yellow" }
        "CRITICAL" { "Red" }
        default { "Gray" }
    }
    
    Write-Host "  Status:      " -NoNewline -ForegroundColor Gray
    Write-Host $heartbeat.status -ForegroundColor $statusColor
    
    Write-Host "  Block:       " -NoNewline -ForegroundColor Gray
    Write-Host $heartbeat.block_height -ForegroundColor Cyan
    
    Write-Host "  Rate:        " -NoNewline -ForegroundColor Gray
    Write-Host "$([Math]::Round($heartbeat.blocks_per_sec, 3)) blocks/sec (expected: $([Math]::Round($heartbeat.expected_rate, 3)))" -ForegroundColor $(if ($heartbeat.within_tolerance) { "Green" } else { "Yellow" })
    
    Write-Host "  Deviation:   " -NoNewline -ForegroundColor Gray
    Write-Host "$([Math]::Round($heartbeat.deviation_percent, 1))%" -ForegroundColor $(if ([Math]::Abs($heartbeat.deviation_percent) -gt 50) { "Yellow" } else { "Green" })
    
    Write-Host "  Last Check:  " -NoNewline -ForegroundColor Gray
    Write-Host ([DateTime]::Parse($heartbeat.timestamp).ToString("yyyy-MM-dd HH:mm:ss")) -ForegroundColor Gray
    
    if ($Detailed) {
        Write-Host ""
        Write-Host "  Tolerance Range: $([Math]::Round($heartbeat.tolerance.lower_bound, 3)) - $([Math]::Round($heartbeat.tolerance.upper_bound, 3)) blocks/sec" -ForegroundColor Gray
        Write-Host "  Reason: $($heartbeat.reason)" -ForegroundColor Gray
        Write-Host "  Check #: $($heartbeat.check)" -ForegroundColor Gray
    }
    
    if ($heartbeat.status -eq "CRITICAL") { $overallStatus = "CRITICAL" }
    elseif ($heartbeat.status -eq "DEGRADED" -and $overallStatus -ne "CRITICAL") { $overallStatus = "DEGRADED" }
} else {
    Write-Host "  No chain heartbeat available" -ForegroundColor Yellow
    Write-Host "  First run: .\scripts\Learn-ChainBaseline.ps1" -ForegroundColor Gray
    Write-Host "  Then start: .\scripts\Watch-ChainHealth.ps1" -ForegroundColor Gray
}
Write-Host ""

# Overall System Health
Write-Host "[OVERALL SYSTEM HEALTH]" -ForegroundColor Cyan
$statusColor = switch ($overallStatus) {
    "HEALTHY" { "Green" }
    "DEGRADED" { "Yellow" }
    "CRITICAL" { "Red" }
    default { "Gray" }
}

Write-Host "  Status:      " -NoNewline -ForegroundColor Gray
Write-Host $overallStatus -ForegroundColor $statusColor
Write-Host ""

Write-Host "===================================================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "[Tips]" -ForegroundColor Gray
Write-Host "  Refresh all:   .\scripts\Show-SystemDashboard.ps1 -Refresh" -ForegroundColor Gray
Write-Host "  Full details:  .\scripts\Show-SystemDashboard.ps1 -Detailed" -ForegroundColor Gray
Write-Host "  Node health:   .\HEALTH_CHECK_UNYKORN.ps1" -ForegroundColor Gray
Write-Host "  Chain monitor: .\scripts\Watch-ChainHealth.ps1" -ForegroundColor Gray
Write-Host ""
