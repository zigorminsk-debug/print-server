param(
    [Parameter(Mandatory)][string]$Path,
    [Parameter(Mandatory)][ValidatePattern('^[A-Fa-f0-9]{40}$')][string]$ExpectedThumbprint,
    [switch]$RequireTimestamp
)
$ErrorActionPreference = 'Stop'
$signature = Get-AuthenticodeSignature -LiteralPath $Path
if ($signature.Status -ne 'Valid') { throw "Invalid Authenticode signature: $($signature.Status) ($Path)" }
if ($signature.SignerCertificate.Thumbprint -ne $ExpectedThumbprint) { throw "Unexpected publisher certificate: $Path" }
if ($RequireTimestamp -and $null -eq $signature.TimeStamperCertificate) { throw "Missing trusted timestamp: $Path" }
[pscustomobject]@{
    file = Split-Path $Path -Leaf
    status = $signature.Status.ToString()
    subject = $signature.SignerCertificate.Subject
    thumbprint = $signature.SignerCertificate.Thumbprint
    timestamped = $null -ne $signature.TimeStamperCertificate
}
