# Test-only certificate on an ephemeral runner. Never used for published releases.
$ErrorActionPreference = 'Stop'
$dir = Join-Path $env:RUNNER_TEMP "signature-test-$([guid]::NewGuid())"
$cert = $null
$trusted = $false
function Expect-Rejection([scriptblock]$Action) {
    $rejected = $false
    try { & $Action | Out-Null } catch { $rejected = $true }
    if (!$rejected) { throw 'Signature policy accepted an invalid input' }
}
try {
    New-Item -ItemType Directory $dir | Out-Null
    $file = Join-Path $dir 'OfficePrint.exe'
    Copy-Item artifacts/publish/OfficePrint.exe $file
    Expect-Rejection { & "$PSScriptRoot/Assert-Signature.ps1" -Path $file -ExpectedThumbprint ('0' * 40) -RequireTimestamp }
    $cert = New-SelfSignedCertificate -Subject 'CN=OfficePrint CI TEST ONLY' -Type CodeSigningCert -CertStoreLocation Cert:\CurrentUser\My
    $public = Join-Path $dir 'test.cer'
    Export-Certificate -Cert $cert -FilePath $public | Out-Null
    Import-Certificate -FilePath $public -CertStoreLocation Cert:\LocalMachine\Root | Out-Null
    $trusted = $true
    Set-AuthenticodeSignature -FilePath $file -Certificate $cert -HashAlgorithm SHA256 | Out-Null
    & "$PSScriptRoot/Assert-Signature.ps1" -Path $file -ExpectedThumbprint $cert.Thumbprint | Out-Null
    Expect-Rejection { & "$PSScriptRoot/Assert-Signature.ps1" -Path $file -ExpectedThumbprint ('0' * 40) }
    Expect-Rejection { & "$PSScriptRoot/Assert-Signature.ps1" -Path $file -ExpectedThumbprint $cert.Thumbprint -RequireTimestamp }
    $bytes = [IO.File]::ReadAllBytes($file)
    $bytes[512] = $bytes[512] -bxor 1
    [IO.File]::WriteAllBytes($file, $bytes)
    Expect-Rejection { & "$PSScriptRoot/Assert-Signature.ps1" -Path $file -ExpectedThumbprint $cert.Thumbprint }
    Write-Host 'Signature policy: unsigned, wrong identity, missing timestamp and modified binary rejected.'
}
finally {
    if ($trusted) { Remove-Item "Cert:\LocalMachine\Root\$($cert.Thumbprint)" -Force }
    if ($cert) { Remove-Item "Cert:\CurrentUser\My\$($cert.Thumbprint)" -DeleteKey -Force }
    Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
}
