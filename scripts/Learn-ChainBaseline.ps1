<#
.SYNOPSIS
    Learns chain baseline by observing block production patterns

.DESCRIPTION
    Collects block production statistics over a configurable period to establish
    normal behavior patterns. Outputs a statistical model used by Watch-ChainHealth
    to distinguish real failures from natural variance.

.PARAMETER RpcUrl
    RPC endpoint URL (default: https://rpc.unykorn.org)

.PARAMETER Duration
    Learning duration in seconds (default: 300 = 5 minutes)

.PARAMETER SampleInterval
    Seconds between samples (default: 10)

.EXAMPLE
    .\scripts\Learn-ChainBaseline.ps1
    .\scripts\Learn-ChainBaseline.ps1 -Duration 600 -SampleInterval 5

.OUTPUTS
    chain-baseline.json with statistical model
#>

param(
    [string]$RpcUrl = "https://rpc.unykorn.org",
    [int]$Duration = 300,
    [int]$SampleInterval = 10
)

$ErrorActionPreference = "Stop"

Write-Host "[>>] Learning chain baseline..." -ForegroundColor Cyan
Write-Host "    RPC: $RpcUrl" -ForegroundColor Gray
Write-Host "    Duration: $Duration seconds" -ForegroundColor Gray
Write-Host "    Sample interval: $SampleInterval seconds" -ForegroundColor Gray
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

# Collect samples
$samples = @()
$iterations = [math]::Floor($Duration / $SampleInterval)
$startTime = Get-Date

Write-Host "Collecting $iterations samples..." -ForegroundColor Yellow

for ($i = 0; $i -lt $iterations; $i++) {
    $block1Hex = Invoke-RpcCall -Url $RpcUrl -Method "eth_blockNumber"
    
    if (-not $block1Hex) {
        Write-Host "[WARN] Failed to fetch block at sample $($i+1)" -ForegroundColor Yellow
        Start-Sleep -Seconds $SampleInterval
        continue
    }
    
    $block1 = [Convert]::ToInt64($block1Hex, 16)
    Start-Sleep -Seconds $SampleInterval
    
    $block2Hex = Invoke-RpcCall -Url $RpcUrl -Method "eth_blockNumber"
    if (-not $block2Hex) {
        Write-Host "[WARN] Failed to fetch block at sample $($i+1)" -ForegroundColor Yellow
        continue
    }
    
    $block2 = [Convert]::ToInt64($block2Hex, 16)
    $blockDelta = $block2 - $block1
    $blocksPerSec = $blockDelta / $SampleInterval
    
    $samples += $blocksPerSec
    
    $progress = [math]::Round((($i + 1) / $iterations) * 100, 1)
    Write-Host "  Sample $($i+1)/$iterations`: $blockDelta blocks in $($SampleInterval)s ($([math]::Round($blocksPerSec, 3)) blocks/sec) - $progress%" -ForegroundColor Gray
}

if ($samples.Count -eq 0) {
    Write-Host "[FAIL] No valid samples collected" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "Calculating statistics..." -ForegroundColor Yellow

# Calculate statistics
$mean = ($samples | Measure-Object -Average).Average
$variance = ($samples | ForEach-Object { [math]::Pow($_ - $mean, 2) } | Measure-Object -Average).Average
$stddev = [math]::Sqrt($variance)
$min = ($samples | Measure-Object -Minimum).Minimum
$max = ($samples | Measure-Object -Maximum).Maximum
$median = ($samples | Sort-Object)[[math]::Floor($samples.Count / 2)]

# Calculate tolerance (2 standard deviations = 95% confidence interval)
$tolerance = 2 * $stddev
$lowerBound = [math]::Max(0, $mean - $tolerance)
$upperBound = $mean + $tolerance

# Build baseline model
$baseline = [PSCustomObject]@{
    timestamp = (Get-Date -Format "o")
    rpc = $RpcUrl
    duration_seconds = $Duration
    sample_interval = $SampleInterval
    sample_count = $samples.Count
    statistics = @{
        mean_blocks_per_sec = [math]::Round($mean, 4)
        median_blocks_per_sec = [math]::Round($median, 4)
        stddev = [math]::Round($stddev, 4)
        min = [math]::Round($min, 4)
        max = [math]::Round($max, 4)
    }
    tolerance = @{
        sigma = 2
        lower_bound = [math]::Round($lowerBound, 4)
        upper_bound = [math]::Round($upperBound, 4)
    }
    interpretation = @{
        expected_range = "$([math]::Round($lowerBound, 2)) - $([math]::Round($upperBound, 2)) blocks/sec"
        confidence = "95% (2 sigma)"
        note = "Rates outside this range indicate anomalies"
    }
}

# Write to file
$outputPath = "chain-baseline.json"
$baseline | ConvertTo-Json -Depth 5 | Out-File -FilePath $outputPath -Encoding UTF8

Write-Host ""
Write-Host "[OK] Baseline learning complete" -ForegroundColor Green
Write-Host ""
Write-Host "Statistics:" -ForegroundColor Cyan
Write-Host "  Mean:   $([math]::Round($mean, 3)) blocks/sec" -ForegroundColor Gray
Write-Host "  Median: $([math]::Round($median, 3)) blocks/sec" -ForegroundColor Gray
Write-Host "  StdDev: $([math]::Round($stddev, 3))" -ForegroundColor Gray
Write-Host "  Range:  $([math]::Round($min, 3)) - $([math]::Round($max, 3)) blocks/sec" -ForegroundColor Gray
Write-Host ""
Write-Host "Anomaly Detection (95% confidence):" -ForegroundColor Cyan
Write-Host "  Normal range: $([math]::Round($lowerBound, 2)) - $([math]::Round($upperBound, 2)) blocks/sec" -ForegroundColor Green
Write-Host "  Values outside this range will trigger alerts" -ForegroundColor Gray
Write-Host ""
Write-Host "[>>] Baseline saved to: $outputPath" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next step: Run .\scripts\Watch-ChainHealth.ps1 to start monitoring" -ForegroundColor Yellow
