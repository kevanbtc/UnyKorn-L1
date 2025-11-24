# TAG_INSTANCE_AS_SPARE.ps1
# Quick utility to mark EC2 instances as available for validator reuse

param(
    [Parameter(Mandatory=$true)]
    [string[]]$InstanceIds,
    
    [string]$Region = "us-east-1",
    
    [ValidateSet("Spare", "ReuseForValidator")]
    [string]$TagType = "Spare"
)

Write-Host "`n╔══════════════════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║                   TAG INSTANCES FOR VALIDATOR REUSE                          ║" -ForegroundColor Cyan
Write-Host "╚══════════════════════════════════════════════════════════════════════════════╝`n" -ForegroundColor Cyan

Write-Host "Marking $($InstanceIds.Count) instance(s) as available for validator duty..." -ForegroundColor Yellow
Write-Host "Tag: $TagType`n" -ForegroundColor Gray

foreach ($id in $InstanceIds) {
    Write-Host "Processing $id..." -ForegroundColor Cyan
    
    # Get current instance details
    $details = aws ec2 describe-instances `
        --region $Region `
        --instance-ids $id `
        --query "Reservations[0].Instances[0].[State.Name,Tags[?Key=='Name'].Value|[0]]" `
        --output json 2>&1
    
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  ❌ Error: $details" -ForegroundColor Red
        continue
    }
    
    $info = $details | ConvertFrom-Json
    $state = $info[0]
    $name = $info[1]
    
    Write-Host "  Current state: $state" -ForegroundColor Gray
    if ($name) {
        Write-Host "  Name: $name" -ForegroundColor Gray
    }
    
    # Apply tag
    if ($TagType -eq "Spare") {
        $tagResult = aws ec2 create-tags `
            --region $Region `
            --resources $id `
            --tags Key=Role,Value=Spare 2>&1
    } else {
        $tagResult = aws ec2 create-tags `
            --region $Region `
            --resources $id `
            --tags Key=ReuseForValidator,Value=true 2>&1
    }
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "  ✅ Tagged successfully`n" -ForegroundColor Green
    } else {
        Write-Host "  ❌ Failed to tag: $tagResult`n" -ForegroundColor Red
    }
}

Write-Host "═══════════════════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "✅ Done! Run .\AUTO_SCALE_VALIDATORS.ps1 to deploy validators from these spares`n" -ForegroundColor Green
