#Requires -Version 5.1
<#
.SYNOPSIS
    Check status of all Unykorn L1 infrastructure
#>

Write-Host ""
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "  UNYKORN L1 INFRASTRUCTURE STATUS CHECK" -ForegroundColor Cyan
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host ""

# Test 1: Main Validator Cluster
Write-Host "[1/5] Main Validator Cluster (3.226.97.70)..." -ForegroundColor Yellow -NoNewline
try {
    $result = ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=no -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "sudo docker ps --filter 'name=unykorn' --format '{{.Names}}' | wc -l" 2>&1
    if ($result -match '^\d+$') {
        $count = [int]$result
        Write-Host " ✅ ONLINE ($count containers)" -ForegroundColor Green
    } else {
        Write-Host " ⚠️  REACHABLE (status unclear)" -ForegroundColor Yellow
    }
} catch {
    Write-Host " ❌ OFFLINE" -ForegroundColor Red
}

# Test 2: Spare Validator Instance
Write-Host "[2/5] Spare Instance (44.198.125.22)..." -ForegroundColor Yellow -NoNewline
try {
    $result = ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=no -i "C:\Users\Kevan\donk x\donkx-prod.pem" ubuntu@44.198.125.22 "echo OK" 2>&1
    if ($result -match "OK") {
        Write-Host " ✅ ONLINE" -ForegroundColor Green
        
        # Check if validators are deployed
        $validators = ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=no -i "C:\Users\Kevan\donk x\donkx-prod.pem" ubuntu@44.198.125.22 "docker ps --filter 'name=unykorn' --format '{{.Names}}' | wc -l" 2>&1
        if ($validators -match '^\d+$' -and [int]$validators -gt 0) {
            Write-Host "      └─ Validators deployed: $validators" -ForegroundColor Gray
        } else {
            Write-Host "      └─ No validators deployed yet" -ForegroundColor Gray
        }
    } else {
        Write-Host " ❌ UNREACHABLE" -ForegroundColor Red
    }
} catch {
    Write-Host " ❌ STOPPED or UNREACHABLE" -ForegroundColor Red
    Write-Host "      └─ Action: Start instance i-0a85c20a1e3eedc37 in AWS Console" -ForegroundColor Yellow
}

# Test 3: RPC Endpoint
Write-Host "[3/5] RPC Endpoint (3.226.97.70:8545)..." -ForegroundColor Yellow -NoNewline
try {
    $rpcResult = ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=no -i "C:\Users\Kevan\donk x\donkx-fastrun.pem" ubuntu@3.226.97.70 "curl -s -X POST -H 'Content-Type: application/json' --data '{\"jsonrpc\":\"2.0\",\"method\":\"eth_blockNumber\",\"params\":[],\"id\":1}' http://localhost:8545 2>&1 | jq -r '.result' 2>/dev/null" 2>&1
    
    if ($rpcResult -match "0x[0-9a-fA-F]+") {
        $blockNum = [Convert]::ToInt32($rpcResult, 16)
        Write-Host " ✅ RESPONDING" -ForegroundColor Green
        Write-Host "      └─ Current block: $blockNum" -ForegroundColor Gray
    } else {
        Write-Host " ⚠️  NOT RESPONDING" -ForegroundColor Yellow
        Write-Host "      └─ Validators may be restarting" -ForegroundColor Gray
    }
} catch {
    Write-Host " ❌ OFFLINE" -ForegroundColor Red
}

# Test 4: Block Explorer
Write-Host "[4/5] Block Explorer (scan.unykorn.org)..." -ForegroundColor Yellow -NoNewline
try {
    $explorerResponse = Invoke-WebRequest -Uri "https://scan.unykorn.org/api/v2/stats" -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop
    if ($explorerResponse.StatusCode -eq 200) {
        $stats = $explorerResponse.Content | ConvertFrom-Json
        Write-Host " ✅ ONLINE" -ForegroundColor Green
        Write-Host "      └─ Indexed blocks: $($stats.total_blocks)" -ForegroundColor Gray
        Write-Host "      └─ Transactions: $($stats.total_transactions)" -ForegroundColor Gray
    }
} catch {
    Write-Host " ⚠️  UNREACHABLE" -ForegroundColor Yellow
}

# Test 5: GitHub Repository
Write-Host "[5/5] GitHub Repository..." -ForegroundColor Yellow -NoNewline
try {
    $gitStatus = git -C $PSScriptRoot status 2>&1
    if ($gitStatus -match "On branch") {
        $branch = (git -C $PSScriptRoot branch --show-current 2>&1).Trim()
        Write-Host " ✅ SYNCED" -ForegroundColor Green
        Write-Host "      └─ Branch: $branch" -ForegroundColor Gray
        
        # Check for uncommitted changes
        $changedFiles = git -C $PSScriptRoot status --porcelain 2>&1
        if ($changedFiles) {
            $fileCount = ($changedFiles | Measure-Object -Line).Lines
            Write-Host "      └─ Uncommitted changes: $fileCount files" -ForegroundColor Yellow
        }
    }
} catch {
    Write-Host " ⚠️  NO GIT" -ForegroundColor Yellow
}

# Summary
Write-Host ""
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "  SUMMARY" -ForegroundColor Cyan
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Main Cluster:   3.226.97.70 (i-0e2a5f8e56fdaa318)" -ForegroundColor White
Write-Host "Spare Instance: 44.198.125.22 (i-0a85c20a1e3eedc37)" -ForegroundColor White
Write-Host "Explorer:       https://scan.unykorn.org" -ForegroundColor White
Write-Host "GitHub:         https://github.com/kevanbtc/UnyKorn-L1" -ForegroundColor White
Write-Host ""
Write-Host "Full guide: .\DEPLOYMENT_QUICK_START.md" -ForegroundColor Gray
Write-Host ""
