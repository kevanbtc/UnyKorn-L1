<#
.SYNOPSIS
    Pre-flight check before creating PR (OPTIONAL)

.DESCRIPTION
    Runs test suite and verifies pass status. This is a VOLUNTARY check
    that developers can run before creating a PR. The CI gate will enforce
    this automatically, so this is just for early feedback.

.EXAMPLE
    .\scripts\Pre-Flight-Check.ps1
    
.NOTES
    This is NOT enforced. CI gate on main/production branches is the enforcement point.
#>

param(
    [switch]$Verbose
)

$ErrorActionPreference = "Stop"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "PRE-FLIGHT CHECK" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Run test suite
Write-Host "[1/2] Running test suite..." -ForegroundColor Yellow
.\scripts\Generate-TestStatus.ps1 | Out-Null

# Check results
Write-Host "[2/2] Checking results..." -ForegroundColor Yellow
Write-Host ""

if (-not (Test-Path "test-status.json")) {
    Write-Host "[FAIL] test-status.json not found" -ForegroundColor Red
    exit 1
}

$status = Get-Content test-status.json -Raw | ConvertFrom-Json

Write-Host "Results:" -ForegroundColor Cyan
Write-Host "  Status:    $($status.status)" -ForegroundColor $(if ($status.status -eq "PRODUCTION_READY") { "Green" } else { "Yellow" })
Write-Host "  Passing:   $($status.stats.passing)" -ForegroundColor Green
Write-Host "  Pending:   $($status.stats.pending)" -ForegroundColor Yellow
Write-Host "  Failing:   $($status.stats.failing)" -ForegroundColor $(if ($status.stats.failing -eq 0) { "Green" } else { "Red" })
Write-Host "  Pass Rate: $($status.stats.passRate)" -ForegroundColor $(if ($status.stats.failing -eq 0) { "Green" } else { "Red" })
Write-Host ""

if ($status.stats.failing -gt 0) {
    Write-Host "========================================" -ForegroundColor Red
    Write-Host "WARNING: $($status.stats.failing) test(s) failing" -ForegroundColor Red
    Write-Host "========================================" -ForegroundColor Red
    Write-Host ""
    Write-Host "Your PR will be BLOCKED by CI gate until these pass." -ForegroundColor Yellow
    Write-Host "Fix failing tests before creating PR to save time." -ForegroundColor Yellow
    Write-Host ""
    exit 1
}

Write-Host "========================================" -ForegroundColor Green
Write-Host "READY FOR PR" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "All tests passing. PR will pass CI gate." -ForegroundColor Green
Write-Host ""

if ($Verbose) {
    Write-Host "Phase 2 RWA: $($status.phase2_rwa.status)" -ForegroundColor Gray
    Write-Host "Phase 3 Bridge: $($status.phase3_bridge.status)" -ForegroundColor Gray
    Write-Host ""
}
