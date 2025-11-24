# TEST EXPLORER CONNECTIVITY
# Comprehensive diagnostics for Otterscan/Blockscout explorer
# Tests: Tunnel, RPC, Docker network, and end-to-end functionality

param(
    [string]$ValidatorIP = "3.226.97.70",
    [string]$SSHKey = "C:\Users\Kevan\donk x\donkx-fastrun.pem"
)

Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "   UNYKORN EXPLORER DIAGNOSTICS" -ForegroundColor Cyan
Write-Host "============================================================`n" -ForegroundColor Cyan

# Test 1: Cloudflare Tunnel
Write-Host "[TEST 1/8] Cloudflare Tunnel Status..." -ForegroundColor Yellow
$tunnelProcess = Get-Process | Where-Object { $_.ProcessName -like "*cloudflared*" }
if ($tunnelProcess) {
    Write-Host "  ✓ Tunnel running (PID: $($tunnelProcess.Id))" -ForegroundColor Green
} else {
    Write-Host "  ✗ Tunnel NOT running" -ForegroundColor Red
    Write-Host "  → Start with: .\START_CLOUDFLARE_TUNNEL.ps1" -ForegroundColor Yellow
}

# Test 2: Public HTTPS Access
Write-Host "`n[TEST 2/8] Public HTTPS Access (scan.unykorn.org)..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "https://scan.unykorn.org" -TimeoutSec 10 -UseBasicParsing
    Write-Host "  ✓ Explorer accessible - HTTP $($response.StatusCode)" -ForegroundColor Green
    Write-Host "  → URL: https://scan.unykorn.org" -ForegroundColor Cyan
} catch {
    Write-Host "  ✗ Not accessible: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 3: Direct RPC Access
Write-Host "`n[TEST 3/8] Direct RPC Access (http://${ValidatorIP}:8545)..." -ForegroundColor Yellow
try {
    $rpcBody = @{jsonrpc='2.0'; method='eth_blockNumber'; params=@(); id=1} | ConvertTo-Json -Compress
    $rpcResponse = Invoke-RestMethod -Uri "http://${ValidatorIP}:8545" -Method Post -Body $rpcBody -ContentType 'application/json' -TimeoutSec 5
    $blockNum = [Convert]::ToInt32($rpcResponse.result, 16)
    Write-Host "  ✓ RPC responding - Block: $blockNum" -ForegroundColor Green
} catch {
    Write-Host "  ✗ RPC not responding: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 4: Docker Containers
Write-Host "`n[TEST 4/8] Docker Container Status..." -ForegroundColor Yellow
$dockerStatus = ssh -o StrictHostKeyChecking=no -i "$SSHKey" ubuntu@${ValidatorIP} "sudo docker ps --format '{{.Names}}: {{.Status}}' | grep -E 'besu|otterscan'" 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "  ✓ Containers running:" -ForegroundColor Green
    $dockerStatus -split "`n" | ForEach-Object { Write-Host "    - $_" -ForegroundColor Cyan }
} else {
    Write-Host "  ✗ Container check failed" -ForegroundColor Red
}

# Test 5: Network Connectivity
Write-Host "`n[TEST 5/8] Docker Network Configuration..." -ForegroundColor Yellow
$besuNet = ssh -o StrictHostKeyChecking=no -i "$SSHKey" ubuntu@${ValidatorIP} "sudo docker inspect unykorn-besu-validator-1 --format '{{.HostConfig.NetworkMode}}'" 2>&1
$otterscanNet = ssh -o StrictHostKeyChecking=no -i "$SSHKey" ubuntu@${ValidatorIP} "sudo docker inspect unykorn-otterscan --format '{{.HostConfig.NetworkMode}}'" 2>&1
if ($besuNet -eq $otterscanNet) {
    Write-Host "  ✓ Both containers on same network: $besuNet" -ForegroundColor Green
} else {
    Write-Host "  ✗ Network mismatch!" -ForegroundColor Red
    Write-Host "    Besu: $besuNet" -ForegroundColor Yellow
    Write-Host "    Otterscan: $otterscanNet" -ForegroundColor Yellow
}

# Test 6: Container IP Addresses
Write-Host "`n[TEST 6/8] Container IP Addresses..." -ForegroundColor Yellow
$besuIP = ssh -o StrictHostKeyChecking=no -i "$SSHKey" ubuntu@${ValidatorIP} "sudo docker inspect unykorn-besu-validator-1 --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'" 2>&1
$otterscanIP = ssh -o StrictHostKeyChecking=no -i "$SSHKey" ubuntu@${ValidatorIP} "sudo docker inspect unykorn-otterscan --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'" 2>&1
Write-Host "  Besu:      $besuIP" -ForegroundColor Cyan
Write-Host "  Otterscan: $otterscanIP" -ForegroundColor Cyan

# Test 7: Otterscan Configuration
Write-Host "`n[TEST 7/8] Otterscan Configuration..." -ForegroundColor Yellow
$otterscanConfig = ssh -o StrictHostKeyChecking=no -i "$SSHKey" ubuntu@${ValidatorIP} "sudo docker exec unykorn-otterscan cat /usr/share/nginx/html/config.json 2>/dev/null" 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "  ✓ Config found:" -ForegroundColor Green
    Write-Host "$otterscanConfig" -ForegroundColor Cyan
} else {
    Write-Host "  ✗ Config not found" -ForegroundColor Red
}

# Test 8: End-to-End RPC Test from Otterscan
Write-Host "`n[TEST 8/8] RPC Connectivity from Otterscan Container..." -ForegroundColor Yellow
$e2eTest = ssh -o StrictHostKeyChecking=no -i "$SSHKey" ubuntu@${ValidatorIP} @"
sudo docker exec unykorn-otterscan sh -c 'wget -qO- --timeout=5 --post-data=\"{\\\"jsonrpc\\\":\\\"2.0\\\",\\\"method\\\":\\\"eth_blockNumber\\\",\\\"params\\\":[],\\\"id\\\":1}\" --header=\"Content-Type: application/json\" http://unykorn-besu-validator-1:8545 2>&1'
"@ 2>&1

if ($e2eTest -match 'result') {
    Write-Host "  [OK] Otterscan can reach Besu RPC" -ForegroundColor Green
    Write-Host "  Response: $e2eTest" -ForegroundColor Cyan
} else {
    Write-Host "  [FAIL] Otterscan cannot reach Besu RPC" -ForegroundColor Red
    Write-Host "  Error: $e2eTest" -ForegroundColor Yellow
}

# Summary
Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "   SUMMARY" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "`nIf all tests pass, the explorer should be fully functional." -ForegroundColor White
Write-Host "Access it at: https://scan.unykorn.org`n" -ForegroundColor Green

Write-Host "Common issues:" -ForegroundColor Yellow
Write-Host "  • Tunnel not running → Run START_CLOUDFLARE_TUNNEL.ps1" -ForegroundColor White
Write-Host "  • RPC not responding → Check Besu container health" -ForegroundColor White
Write-Host "  • Network mismatch → Recreate containers on same network" -ForegroundColor White
Write-Host "  • Config missing → Rebuild Otterscan container with config`n" -ForegroundColor White
