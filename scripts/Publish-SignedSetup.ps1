# Run only on a disposable Windows runner, behind the code-signing environment.
# Never print PFX/password or pass the password on a command line.
$ErrorActionPreference = 'Stop'
if ($env:SIGNING_CERTIFICATE_SHA1 -notmatch '^[A-Fa-f0-9]{40}$') { throw 'Expected certificate thumbprint is required' }
if (!$env:SIGNING_PFX_BASE64 -or !$env:SIGNING_PFX_PASSWORD) { throw 'Signing secrets are not configured' }
$signtool = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\signtool.exe" |
    Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
if (!$signtool) { throw 'Windows SDK signtool.exe is required' }
$iscc = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe"
if (!(Test-Path $iscc)) { throw 'Inno Setup 6 is required' }
$pfx = Join-Path $env:RUNNER_TEMP "$([guid]::NewGuid()).pfx"
$certificates = @()
try {
    [IO.File]::WriteAllBytes($pfx, [Convert]::FromBase64String($env:SIGNING_PFX_BASE64))
    $password = ConvertTo-SecureString $env:SIGNING_PFX_PASSWORD -AsPlainText -Force
    $certificates = @(Import-PfxCertificate -FilePath $pfx -CertStoreLocation Cert:\CurrentUser\My -Password $password)
    $cert = $certificates | Where-Object Thumbprint -EQ $env:SIGNING_CERTIFICATE_SHA1
    if (!$cert -or !$cert.HasPrivateKey) { throw 'Expected code-signing certificate/private key is missing' }
    if ($cert.NotAfter -le (Get-Date) -or $cert.NotBefore -gt (Get-Date)) { throw 'Signing certificate is outside its validity period' }
    $eku = $cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.37' }
    if (!$eku -or '1.3.6.1.5.5.7.3.3' -notin @($eku.EnhancedKeyUsages.Value)) { throw 'Certificate must support code signing' }
    $timestamp = 'http://timestamp.digicert.com'
    $app = (Resolve-Path artifacts/publish/OfficePrint.exe).Path
    & $signtool sign /sha1 $cert.Thumbprint /fd SHA256 /tr $timestamp /td SHA256 $app
    if ($LASTEXITCODE -ne 0) { throw 'Application signing failed' }
    $report = @(& "$PSScriptRoot/Assert-Signature.ps1" -Path $app -ExpectedThumbprint $cert.Thumbprint -RequireTimestamp)
    # Inno signs both setup and embedded uninstaller with the same identity.
    $command = '"' + $signtool + '" sign /sha1 ' + $cert.Thumbprint + ' /fd SHA256 /tr ' + $timestamp + ' /td SHA256 $f'
    & $iscc "/DAppVersion=$env:BUILD_VERSION" "/DPublishDir=$env:GITHUB_WORKSPACE\artifacts\publish" `
        '/DEnableSigning=1' "/SOfficePrintSign=$command" installer/OfficePrint.iss
    if ($LASTEXITCODE -ne 0) { throw 'Signed installer build failed' }
    $setup = Get-Item 'artifacts/installer/OfficePrint-Setup-*-win-x64.exe'
    $report += & "$PSScriptRoot/Assert-Signature.ps1" -Path $setup.FullName -ExpectedThumbprint $cert.Thumbprint -RequireTimestamp
    $report | ConvertTo-Json -Depth 4 | Set-Content artifacts/installer/signature-report.json -Encoding utf8
    ./installer/Smoke-Test.ps1 -ExpectedThumbprint $cert.Thumbprint
}
finally {
    Remove-Item $pfx -Force -ErrorAction SilentlyContinue
    foreach ($item in $certificates) {
        Remove-Item "Cert:\CurrentUser\My\$($item.Thumbprint)" -DeleteKey -ErrorAction SilentlyContinue
    }
    $env:SIGNING_PFX_BASE64 = $null
    $env:SIGNING_PFX_PASSWORD = $null
}
