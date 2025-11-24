# Unykorn Atomic Diagnostic Tools

## Philosophy

Each tool does **ONE thing** and outputs to a **standard location**. Tools are:
- **Atomic**: Independent, no dependencies on each other
- **Composable**: Output files are consumed by other tools
- **Reliable**: ~20-30 lines, PowerShell-native, zero runtime dependencies
- **Portable**: File-based communication, no servers, no ports

## Quick Start

```powershell
# Generate test status
.\scripts\Generate-TestStatus.ps1

# Generate contract status
.\scripts\Generate-ContractStatus.ps1

# View unified dashboard
.\scripts\Show-SystemDashboard.ps1

# View with details
.\scripts\Show-SystemDashboard.ps1 -Detailed

# Refresh all and display
.\scripts\Show-SystemDashboard.ps1 -Refresh
```

## Tools

### 1. Generate-TestStatus.ps1
**Purpose**: Run test suite and output clean JSON  
**Output**: `test-status.json`  
**Runtime**: ~2 seconds (depends on test suite)  

```powershell
.\scripts\Generate-TestStatus.ps1
```

**Output Schema**:
```json
{
  "timestamp": "2025-11-24T10:14:48Z",
  "version": "2.0.0",
  "duration": "40ms",
  "stats": {
    "total": 178,
    "passing": 98,
    "pending": 80,
    "failing": 0,
    "passRate": "55.1%"
  },
  "status": "PRODUCTION_READY",
  "contracts_validated": ["UnyUSDStablecoin", "CollateralManager", ...],
  "phase2_rwa": {
    "status": "Production Ready",
    "note": "65 passing, 35 justified skips"
  },
  "phase3_bridge": {
    "status": "Needs API Rewrite",
    "note": "33 passing, 45 pending"
  }
}
```

### 2. Generate-ContractStatus.ps1
**Purpose**: Query deployed contracts and output state  
**Output**: `contract-status.json`  
**Runtime**: < 1 second (file-based, no RPC calls yet)  

```powershell
.\scripts\Generate-ContractStatus.ps1
.\scripts\Generate-ContractStatus.ps1 -Network "hardhat"
.\scripts\Generate-ContractStatus.ps1 -RpcUrl "http://localhost:8545"
```

**Output Schema**:
```json
{
  "timestamp": "2025-11-24T10:15:00Z",
  "network": "hardhat",
  "rpc": "http://localhost:8545",
  "status": "DEPLOYED",
  "total": 7,
  "active": 7,
  "contracts": [
    {
      "name": "UnyUSDStablecoin",
      "address": "0x1234...5678",
      "status": "DEPLOYED",
      "verified": false
    }
  ]
}
```

### 3. Show-SystemDashboard.ps1
**Purpose**: Read all JSON files and display unified view  
**Input**: Reads `test-status.json`, `contract-status.json`  
**Output**: Formatted console display  

```powershell
.\scripts\Show-SystemDashboard.ps1
.\scripts\Show-SystemDashboard.ps1 -Detailed
.\scripts\Show-SystemDashboard.ps1 -Refresh  # Runs generators first
```

### 4. HEALTH_CHECK_UNYKORN.ps1 (Updated)
**Purpose**: Full infrastructure health check + test status  
**Input**: Reads `test-status.json` (optional)  
**Output**: Health score + detailed status  

```powershell
.\HEALTH_CHECK_UNYKORN.ps1
.\HEALTH_CHECK_UNYKORN.ps1 -Detailed
```

## Automation Examples

### Daily Test Status
```powershell
# Schedule this daily at 2 AM
$trigger = New-ScheduledTaskTrigger -Daily -At 2AM
$action = New-ScheduledTaskAction -Execute "powershell.exe" `
  -Argument "-File C:\path\to\scripts\Generate-TestStatus.ps1"
Register-ScheduledTask -TaskName "Unykorn Test Status" `
  -Trigger $trigger -Action $action
```

### CI/CD Integration
```yaml
# GitHub Actions
- name: Generate test status
  run: |
    pwsh -File scripts/Generate-TestStatus.ps1
    
- name: Upload test status artifact
  uses: actions/upload-artifact@v3
  with:
    name: test-status
    path: test-status.json
```

### Pre-Deployment Check
```powershell
# Pre-deployment script
.\scripts\Generate-TestStatus.ps1
$status = Get-Content test-status.json | ConvertFrom-Json

if ($status.stats.failing -gt 0) {
    Write-Error "Cannot deploy - $($status.stats.failing) tests failing"
    exit 1
}

if ($status.status -ne "PRODUCTION_READY") {
    Write-Warning "Status: $($status.status)"
}

# Proceed with deployment
.\scripts\deploy-contracts.ps1
```

## File Locations

All JSON files are written to project root:
```
unykorn-mainnet-1337/
├── test-status.json           # Test suite results
├── contract-status.json       # Deployed contract state
└── scripts/
    ├── Generate-TestStatus.ps1
    ├── Generate-ContractStatus.ps1
    └── Show-SystemDashboard.ps1
```

## Why This Architecture?

### Before (Overengineered)
- ❌ 300+ line Node.js HTTP server
- ❌ Express, caching, child processes
- ❌ Port management (8546)
- ❌ Single point of failure
- ❌ Complex debugging
- ❌ Node.js dependency

### After (Atomic)
- ✅ ~20-30 lines per tool
- ✅ PowerShell-native
- ✅ File-based communication
- ✅ Each tool independent
- ✅ Simple debugging: `cat test-status.json`
- ✅ Zero runtime dependencies

## Troubleshooting

### Test status not appearing
```powershell
# Check if file exists
Test-Path test-status.json

# Regenerate
.\scripts\Generate-TestStatus.ps1

# View raw JSON
Get-Content test-status.json | ConvertFrom-Json | ConvertTo-Json -Depth 5
```

### Contract status empty
```powershell
# Check for deployment file
Test-Path deployment-addresses-phase2.json

# Run with verbose
.\scripts\Generate-ContractStatus.ps1 -Verbose
```

### Encoding issues
All tools use UTF8 encoding and avoid emojis to ensure PowerShell 5.1 compatibility.

## CI/CD Integration

### Test Gate (Automated)

A GitHub Actions workflow enforces test quality on protected branches:

```yaml
# .github/workflows/test-gate.yml
# Blocks PRs/merges to main/production if tests fail
```

**Enforcement**: Automatic on `main` and `production` branches  
**Cost**: ~2 seconds per merge attempt  
**Result**: Zero failing tests can reach production  

### Pre-Flight Check (Optional)

Developers can run local check before creating PR:

```powershell
.\scripts\Pre-Flight-Check.ps1
```

**This is voluntary** - CI gate is the enforcement point. Pre-flight just gives faster feedback.

## Future Enhancements

1. **Generate-EventStatus.ps1**: Monitor blockchain events
2. **Generate-NodeHealth.ps1**: Export node metrics to JSON
3. **Sync-Explorer.ps1**: Copy JSON files to explorer public directory
4. **Watch-TestStatus.ps1**: Continuous file watcher + auto-refresh

## Contributing

When adding new diagnostic tools, follow these principles:
1. One tool = One output file
2. ~20-30 lines maximum
3. Output JSON to project root
4. Use standard schema (timestamp, version, status)
5. Handle missing data gracefully
6. Include -Verbose switch for debugging
7. Use ASCII output (no emojis)
