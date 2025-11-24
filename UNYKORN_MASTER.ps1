# UNYKORN MASTER CONTROL
# Complete infrastructure management for Unykorn Mainnet

param(
    [Parameter(Mandatory=$false)]
    [ValidateSet('status', 'deploy-explorer', 'promote-validator', 'start-tunnel', 'full-check')]
    [string]$Action = 'status'
)

$ErrorActionPreference = "Continue"

Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "   UNYKORN MAINNET - MASTER CONTROL" -ForegroundColor Cyan
Write-Host "============================================================`n" -ForegroundColor Cyan

switch ($Action) {
    'status' {
        Write-Host "Running health check...`n" -ForegroundColor Yellow
        & "$PSScriptRoot\HEALTH_CHECK_UNYKORN.ps1"
    }
    
    'deploy-explorer' {
        Write-Host "Deploying Blockscout explorer...`n" -ForegroundColor Yellow
        & "$PSScriptRoot\DEPLOY_BLOCKSCOUT_COMPLETE.ps1"
        Write-Host "`n[INFO] Restart tunnel: .\UNYKORN_MASTER.ps1 -Action start-tunnel`n" -ForegroundColor Cyan
    }
    
    'promote-validator' {
        Write-Host "Promoting spare to Validator #2...`n" -ForegroundColor Yellow
        & "$PSScriptRoot\PROMOTE_SPARE_TO_VALIDATOR.ps1"
    }
    
    'start-tunnel' {
        Write-Host "Starting Cloudflare tunnel...`n" -ForegroundColor Yellow
        Write-Host "[INFO] Press Ctrl+C to stop.`n" -ForegroundColor Cyan
        & "$PSScriptRoot\START_CLOUDFLARE_TUNNEL.ps1"
    }
    
    'full-check' {
        Write-Host "Running diagnostics...`n" -ForegroundColor Yellow
        
        Write-Host "--- HEALTH CHECK ---" -ForegroundColor Cyan
        & "$PSScriptRoot\HEALTH_CHECK_UNYKORN.ps1"
        
        Write-Host "`n--- AWS INFRASTRUCTURE ---" -ForegroundColor Cyan
        $env:AWS_ACCESS_KEY_ID="AWS_ACCESS_KEY_ID_REDACTED"
        $env:AWS_SECRET_ACCESS_KEY="Db+zXtWcMLjnaM+9rwv6E0sfJpkotqCw0Rfy6Ih9"
        $env:AWS_DEFAULT_REGION="us-east-1"
        
        Write-Host "Running instances:" -ForegroundColor Yellow
        aws ec2 describe-instances --region us-east-1 --filters "Name=instance-state-name,Values=running" --query "Reservations[*].Instances[*].{ID:InstanceId,IP:PublicIpAddress,Name:Tags[?Key=='Name']|[0].Value,Project:Tags[?Key=='Project']|[0].Value}" --output table
        
        Write-Host "`nCloudflare tunnels:" -ForegroundColor Yellow
        $env:PATH += ";$env:USERPROFILE"
        if (Get-Command cloudflared -ErrorAction SilentlyContinue) {
            cloudflared tunnel list
        } else {
            Write-Host "[WARN] cloudflared not found" -ForegroundColor Yellow
        }
    }
}

Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "Available Actions:" -ForegroundColor White
Write-Host "  status            - Health check (default)" -ForegroundColor Gray
Write-Host "  deploy-explorer   - Deploy Blockscout" -ForegroundColor Gray
Write-Host "  promote-validator - Add Validator #2" -ForegroundColor Gray
Write-Host "  start-tunnel      - Start Cloudflare tunnel" -ForegroundColor Gray
Write-Host "  full-check        - Full diagnostics" -ForegroundColor Gray
Write-Host "`nExamples:" -ForegroundColor White
Write-Host "  .\UNYKORN_MASTER.ps1" -ForegroundColor Cyan
Write-Host "  .\UNYKORN_MASTER.ps1 -Action deploy-explorer" -ForegroundColor Cyan
Write-Host "============================================================`n" -ForegroundColor Cyan
