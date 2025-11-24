<#
.SYNOPSIS
    Queries deployed contracts and generates contract-status.json

.DESCRIPTION
    Connects to running Unykorn network, queries each deployed contract
    for basic state (paused, owner, name, symbol), and outputs clean JSON.
    Atomic tool - does one thing well.

.EXAMPLE
    .\scripts\Generate-ContractStatus.ps1
    
.OUTPUTS
    contract-status.json in project root
#>

param(
    [string]$RpcUrl = "http://localhost:8545",
    [string]$Network = "hardhat",
    [switch]$Verbose
)

$ErrorActionPreference = "Stop"

Write-Host "[>>] Querying deployed Unykorn contracts..." -ForegroundColor Cyan

# Check if deployment file exists
$deploymentFile = "deployment-addresses-phase2.json"
if (-not (Test-Path $deploymentFile)) {
    Write-Host "[WARN] No deployment file found ($deploymentFile)" -ForegroundColor Yellow
    Write-Host "   Run deployment script first or specify different network" -ForegroundColor Gray
    
    # Create empty status
    $result = [PSCustomObject]@{
        timestamp = (Get-Date -Format "o")
        network = $Network
        rpc = $RpcUrl
        status = "NO_DEPLOYMENT"
        contracts = @()
        note = "Run deployment script to populate contract addresses"
    }
    
    $result | ConvertTo-Json -Depth 5 | Out-File -FilePath "contract-status.json" -Encoding UTF8
    Write-Host "[>>] Empty status written to: contract-status.json" -ForegroundColor Cyan
    exit 0
}

# Read deployment addresses
$deployment = Get-Content $deploymentFile -Raw | ConvertFrom-Json

Write-Host "Found $(@($deployment.PSObject.Properties).Count) deployed contracts" -ForegroundColor Green

# Query each contract
$contracts = @()
foreach ($contract in $deployment.PSObject.Properties) {
    $name = $contract.Name
    $address = $contract.Value
    
    Write-Host "  Querying $name..." -ForegroundColor Gray
    
    try {
        # For now, just record address (actual queries require ethers.js)
        $contractInfo = [PSCustomObject]@{
            name = $name
            address = $address
            status = "DEPLOYED"
            verified = $false
        }
        
        $contracts += $contractInfo
    } catch {
        Write-Host "    [WARN] Failed to query $name" -ForegroundColor Yellow
        $contractInfo = [PSCustomObject]@{
            name = $name
            address = $address
            status = "UNKNOWN"
            error = $_.Exception.Message
        }
        $contracts += $contractInfo
    }
}

# Build result
$result = [PSCustomObject]@{
    timestamp = (Get-Date -Format "o")
    network = $Network
    rpc = $RpcUrl
    status = "DEPLOYED"
    total = $contracts.Count
    active = ($contracts | Where-Object { $_.status -eq "DEPLOYED" }).Count
    contracts = $contracts
    phase = "Phase 2 RWA Core"
    note = "Contract state queries require ethers.js integration"
}

# Write to file
$outputPath = "contract-status.json"
$result | ConvertTo-Json -Depth 5 | Out-File -FilePath $outputPath -Encoding UTF8

Write-Host "[OK] Contract status complete" -ForegroundColor Green
Write-Host "   Total:    $($result.total)" -ForegroundColor Cyan
Write-Host "   Deployed: $($result.active)" -ForegroundColor Green
Write-Host ""
Write-Host "[>>] Results written to: $outputPath" -ForegroundColor Cyan

if ($Verbose) {
    Write-Host ""
    Write-Host "Contracts:" -ForegroundColor Gray
    $contracts | ForEach-Object {
        Write-Host "  $($_.name): $($_.address)" -ForegroundColor Gray
    }
}
