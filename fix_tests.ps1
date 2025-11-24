# Fix updateProfile calls across all test files
$files = Get-ChildItem -Path 'test\rwa\*.spec.js' -Recurse

foreach ($file in $files) {
    $content = Get-Content $file.FullName -Raw
    
    # Pattern: updateProfile(address, bool, bool, expiry, \"XX\")
    # Convert to: updateProfile(address, \"0xXXXX\", keccak256(...), bool)
    
    $content = $content -replace 'updateProfile\(([^,]+),\s*true,\s*true,\s*([^,]+),\s*\"US\"\)', 'updateProfile(, \"0x5553\", ethers.keccak256(ethers.toUtf8Bytes(\"kyc-$1\")), true)'
    $content = $content -replace 'updateProfile\(([^,]+),\s*true,\s*false,\s*([^,]+),\s*\"US\"\)', 'updateProfile(, \"0x5553\", ethers.keccak256(ethers.toUtf8Bytes(\"kyc-$1\")), false)'
    $content = $content -replace 'updateProfile\(([^,]+),\s*true,\s*true,\s*([^,]+),\s*\"GB\"\)', 'updateProfile(, \"0x4742\", ethers.keccak256(ethers.toUtf8Bytes(\"kyc-$1\")), true)'
    $content = $content -replace 'updateProfile\(([^,]+),\s*true,\s*false,\s*([^,]+),\s*\"GB\"\)', 'updateProfile(, \"0x4742\", ethers.keccak256(ethers.toUtf8Bytes(\"kyc-$1\")), false)'
    $content = $content -replace 'updateProfile\(([^,]+),\s*true,\s*true,\s*([^,]+),\s*\"CN\"\)', 'updateProfile(, \"0x434E\", ethers.keccak256(ethers.toUtf8Bytes(\"kyc-$1\")), true)'
    $content = $content -replace 'updateProfile\(([^,]+),\s*true,\s*true,\s*([^,]+),\s*\"SG\"\)', 'updateProfile(, \"0x5347\", ethers.keccak256(ethers.toUtf8Bytes(\"kyc-$1\")), true)'
    
    Set-Content -Path $file.FullName -Value $content
}

Write-Host \"Updated updateProfile calls in all test files\" -ForegroundColor Green
