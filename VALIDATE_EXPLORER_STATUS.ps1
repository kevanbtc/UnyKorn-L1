<#
.SYNOPSIS
    Validates Unykorn Mainnet Explorer Status and Accessibility
#>

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  UNYKORN MAINNET - EXPLORER VALIDATION" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# ============================================
# 1. RPC ENDPOINT VALIDATION
# ============================================
Write-Host "[1/4] Testing RPC Endpoints..." -ForegroundColor Yellow

$rpcEndpoints = @(
    @{ Name = "Direct AWS RPC"; URL = "http://3.226.97.70:8545" }
    @{ Name = "Public RPC (Cloudflare)"; URL = "https://rpc.unykorn.org" }
)

foreach ($endpoint in $rpcEndpoints) {
    Write-Host "  → Testing $($endpoint.Name)..." -NoNewline
    
    try {
        $body = @{
            jsonrpc = "2.0"
            method = "eth_blockNumber"
            params = @()
            id = 1
        } | ConvertTo-Json -Compress
        
        $response = Invoke-RestMethod -Uri $endpoint.URL -Method Post `
            -ContentType 'application/json' -Body $body -TimeoutSec 5 -ErrorAction Stop
        
        if ($response.result) {
            $blockNum = [Convert]::ToInt32($response.result, 16)
            Write-Host " ✓ WORKING (Block: $blockNum)" -ForegroundColor Green
            $results.RPC[$endpoint.Name] = @{
                Status = "OK"
                Block = $blockNum
                URL = $endpoint.URL
            }
        } else {
            Write-Host " ✗ Invalid Response" -ForegroundColor Red
            $results.RPC[$endpoint.Name] = @{ Status = "ERROR"; Error = "No result" }
        }
    }
    catch {
        Write-Host " ✗ FAILED" -ForegroundColor Red
        $results.RPC[$endpoint.Name] = @{ Status = "ERROR"; Error = $_.Exception.Message }
    }
}

# ============================================
# 2. EXPLORER SERVICE VALIDATION
# ============================================
Write-Host "`n[2/4] Testing Explorer Services..." -ForegroundColor Yellow

$explorerEndpoints = @(
    @{ Name = "Blockscout (AWS Direct)"; URL = "http://3.226.97.70:4000"; Type = "Blockscout" }
    @{ Name = "Otterscan (AWS Direct)"; URL = "http://3.226.97.70:5100"; Type = "Otterscan" }
    @{ Name = "Explorer (Cloudflare)"; URL = "https://scan.unykorn.org"; Type = "Unknown" }
)

foreach ($endpoint in $explorerEndpoints) {
    Write-Host "  → Testing $($endpoint.Name)..." -NoNewline
    
    try {
        $response = Invoke-WebRequest -Uri $endpoint.URL -TimeoutSec 5 -ErrorAction Stop -UseBasicParsing
        
        if ($response.StatusCode -eq 200) {
            # Check content type
            $isHTML = $response.Content -like "*<!DOCTYPE*" -or $response.Content -like "*<html*"
            
            if ($isHTML) {
                Write-Host " ✓ RESPONDING (HTML)" -ForegroundColor Green
                
                # Try to detect type
                $type = $endpoint.Type
                if ($response.Content -like "*Otterscan*") { $type = "Otterscan" }
                if ($response.Content -like "*Blockscout*") { $type = "Blockscout" }
                
                $results.Explorer[$endpoint.Name] = @{
                    Status = "OK"
                    Type = $type
                    URL = $endpoint.URL
                }
            } else {
                Write-Host " ⚠ Unexpected Content" -ForegroundColor Yellow
                $results.Explorer[$endpoint.Name] = @{ Status = "WARNING"; Error = "Non-HTML response" }
            }
        }
    }
    catch {
        Write-Host " ✗ NOT ACCESSIBLE" -ForegroundColor Red
        $results.Explorer[$endpoint.Name] = @{ Status = "ERROR"; Error = $_.Exception.Message }
    }
}

# ============================================
# 3. DNS RESOLUTION VALIDATION
# ============================================
Write-Host "`n[3/4] Validating DNS Resolution..." -ForegroundColor Yellow

$domains = @("rpc.unykorn.org", "ws.unykorn.org", "scan.unykorn.org")

foreach ($domain in $domains) {
    Write-Host "  → Resolving $domain..." -NoNewline
    
    try {
        $dnsResult = Resolve-DnsName -Name $domain -ErrorAction Stop
        
        if ($dnsResult) {
            $type = $dnsResult[0].Type
            $target = if ($type -eq "CNAME") { $dnsResult[0].NameHost } else { $dnsResult[0].IPAddress }
            
            Write-Host " ✓ $type → $target" -ForegroundColor Green
            $results.DNS[$domain] = @{
                Status = "OK"
                Type = $type
                Target = $target
            }
        }
    }
    catch {
        Write-Host " ✗ FAILED" -ForegroundColor Red
        $results.DNS[$domain] = @{ Status = "ERROR"; Error = $_.Exception.Message }
    }
}

# ============================================
# 4. CLOUDFLARE TUNNEL VALIDATION
# ============================================
Write-Host "`n[4/4] Checking Cloudflare Tunnel..." -ForegroundColor Yellow

Write-Host "  → Looking for cloudflared process..." -NoNewline
$tunnelProcess = Get-Process cloudflared -ErrorAction SilentlyContinue

if ($tunnelProcess) {
    Write-Host " ✓ RUNNING (PID: $($tunnelProcess.Id))" -ForegroundColor Green
    $results.Tunnel["Status"] = "RUNNING"
    $results.Tunnel["PID"] = $tunnelProcess.Id
    $results.Tunnel["StartTime"] = $tunnelProcess.StartTime
} else {
    Write-Host " ✗ NOT RUNNING" -ForegroundColor Red
    $results.Tunnel["Status"] = "STOPPED"
}
}

# ============================================
# SUMMARY REPORT
# ============================================
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  VALIDATION SUMMARY" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# RPC Summary
Write-Host "📡 RPC Endpoints:" -ForegroundColor White
$rpcOK = ($results.RPC.Values | Where-Object { $_.Status -eq "OK" }).Count
$rpcTotal = $results.RPC.Count
Write-Host "   $rpcOK/$rpcTotal operational" -ForegroundColor $(if ($rpcOK -eq $rpcTotal) { "Green" } else { "Yellow" })

# Explorer Summary
Write-Host "`n🔍 Explorer Services:" -ForegroundColor White
$explorerOK = ($results.Explorer.Values | Where-Object { $_.Status -eq "OK" }).Count
$explorerTotal = $results.Explorer.Count
Write-Host "   $explorerOK/$explorerTotal accessible" -ForegroundColor $(if ($explorerOK -gt 0) { "Green" } else { "Red" })

# DNS Summary
Write-Host "`n🌐 DNS Resolution:" -ForegroundColor White
$dnsOK = ($results.DNS.Values | Where-Object { $_.Status -eq "OK" }).Count
$dnsTotal = $results.DNS.Count
Write-Host "   $dnsOK/$dnsTotal domains resolved" -ForegroundColor $(if ($dnsOK -eq $dnsTotal) { "Green" } else { "Yellow" })

# Tunnel Summary
Write-Host "`n🔒 Cloudflare Tunnel:" -ForegroundColor White
Write-Host "   $($results.Tunnel.Status)" -ForegroundColor $(if ($results.Tunnel.Status -eq "RUNNING") { "Green" } else { "Red" })

# ============================================
# RECOMMENDATIONS
# ============================================
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  RECOMMENDATIONS" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

$issues = @()

# Check RPC issues
if ($results.RPC["Direct AWS RPC"].Status -ne "OK") {
    $issues += "❌ Direct RPC endpoint not responding - Validator may be down"
}

if ($results.RPC["Public RPC (Cloudflare)"].Status -ne "OK") {
    $issues += "⚠️ Public RPC not accessible - Check DNS and Cloudflare tunnel"
}

# Check Explorer issues
$anyExplorerWorking = ($results.Explorer.Values | Where-Object { $_.Status -eq "OK" }).Count -gt 0

if (-not $anyExplorerWorking) {
    $issues += "❌ NO EXPLORER SERVICES RUNNING - Deploy Otterscan or Blockscout"
    $issues += "   → Option 1: Deploy Otterscan container on AWS (recommended)"
    $issues += "   → Option 2: Deploy Blockscout on AWS"
}

# Check tunnel issues
if ($results.Tunnel.Status -ne "RUNNING") {
    $issues += "⚠️ Cloudflare tunnel not running - Start tunnel for public access"
}

# Check DNS CNAME issues
foreach ($domain in @("rpc.unykorn.org", "scan.unykorn.org")) {
    if ($results.DNS[$domain].Type -eq "A") {
        $issues += "⚠️ $domain using A record instead of CNAME - Should point to tunnel"
    }
}

if ($issues.Count -eq 0) {
    Write-Host "✅ All systems operational!" -ForegroundColor Green
} else {
    foreach ($issue in $issues) {
        Write-Host $issue -ForegroundColor Yellow
    }
}

# ============================================
# NEXT STEPS
# ============================================
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  NEXT STEPS TO ENABLE EXPLORER" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

if (-not $anyExplorerWorking) {
    Write-Host "1. Deploy Otterscan on AWS validator:" -ForegroundColor White
    Write-Host "   ssh -i unykorn-validator.pem ubuntu@3.226.97.70" -ForegroundColor Gray
    Write-Host "   docker run -d -p 5100:80 --name otterscan \" -ForegroundColor Gray
    Write-Host "     -e ERIGON_URL=http://localhost:8545 \" -ForegroundColor Gray
    Write-Host "     otterscan/otterscan:latest" -ForegroundColor Gray
    Write-Host ""
    Write-Host "2. Update cloudflare-tunnel.yml to route scan.unykorn.org to port 5100" -ForegroundColor White
    Write-Host ""
    Write-Host "3. Restart Cloudflare tunnel" -ForegroundColor White
    Write-Host ""
    Write-Host "4. Test: https://scan.unykorn.org" -ForegroundColor White
}

Write-Host "`n========================================`n" -ForegroundColor Cyan

# Return results object
return $results
