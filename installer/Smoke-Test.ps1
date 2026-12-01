param([string]$ExpectedThumbprint)
$ErrorActionPreference = 'Stop'
$setup = Get-Item 'artifacts/installer/OfficePrint-Setup-*-win-x64.exe'
$installed = Join-Path $env:ProgramFiles 'OfficePrint'
$install = Start-Process $setup.FullName -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-' -Wait -PassThru
if ($install.ExitCode -ne 0) { throw "Setup failed: $($install.ExitCode)" }
$exe = Join-Path $installed 'OfficePrint.exe'
if (!(Test-Path $exe)) { throw 'Installed EXE missing' }
if (!(Test-Path (Join-Path $installed 'catalog.json'))) { throw 'Installed catalog missing' }
$app = $null
try {
    if ($ExpectedThumbprint) {
        & "$PSScriptRoot/../scripts/Assert-Signature.ps1" -Path $exe -ExpectedThumbprint $ExpectedThumbprint -RequireTimestamp | Out-Null
        & "$PSScriptRoot/../scripts/Assert-Signature.ps1" -Path (Join-Path $installed 'unins000.exe') -ExpectedThumbprint $ExpectedThumbprint -RequireTimestamp | Out-Null
    }
    $app = Start-Process $exe -PassThru
    $deadline = (Get-Date).AddSeconds(45)
    do {
        Start-Sleep -Milliseconds 500
        $app.Refresh()
        if ($app.HasExited) { throw "Client exited at startup: $($app.ExitCode)" }
    } while ($app.MainWindowHandle -eq 0 -and (Get-Date) -lt $deadline)
    if ($app.MainWindowHandle -eq 0) { throw 'Client did not show its main window' }
    if ($app.MainWindowTitle -notlike 'OfficePrint*') { throw "Unexpected window: $($app.MainWindowTitle)" }
    Write-Host "Window opened successfully: $($app.MainWindowTitle)"
    $null = $app.CloseMainWindow()
    if (!$app.WaitForExit(10000)) { throw 'Client did not close normally' }
    if ($app.ExitCode -ne 0) { throw "Client exited with error: $($app.ExitCode)" }
}
finally {
    if ($null -ne $app -and !$app.HasExited) { $app.Kill(); $app.WaitForExit() }
    $uninstaller = Join-Path $installed 'unins000.exe'
    if (Test-Path $uninstaller) {
        $remove = Start-Process $uninstaller -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait -PassThru
        if ($remove.ExitCode -ne 0) { throw "Uninstall failed: $($remove.ExitCode)" }
    }
}
if (Test-Path $exe) { throw 'Client EXE remains after uninstall' }
Write-Host 'Setup / launch / uninstall smoke test passed. No real printer or AD tests performed.'
