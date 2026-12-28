#requires -Version 7.2
# Compare the two synthetic back buffers on the same Windows image.
# The old probe uses the same test media and notices as the new one.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{64}$')][string]$Reference,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{64}$')][string]$Archive
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '..'
$trial = Join-Path ([IO.Path]::GetTempPath()) ('BloodCueFrames-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory((Join-Path $trial 'dist'))
[void][IO.Directory]::CreateDirectory((Join-Path $trial 'tests'))
Copy-Item -LiteralPath (Join-Path $root 'testdata') -Recurse -Destination $trial
# Only the reference uses its own marker list. The candidate has already
# passed the full current suite and supplied both frames for this comparison.
Copy-Item -LiteralPath (Join-Path $root 'before/tests/native-probe.ps1') -Destination (Join-Path $trial 'tests')
Copy-Item -LiteralPath (Join-Path $root 'dist/ReferenceProbe.exe') -Destination (Join-Path $trial 'dist/BloodCueLocalProbe.exe')
Copy-Item -LiteralPath (Join-Path $root 'dist/BloodCue-Local-win-x64.zip') -Destination (Join-Path $trial 'dist')
& (Join-Path $trial 'tests/native-probe.ps1') -Sha256 $Reference -ZipSha256 $Archive -SaveFrames
foreach ($scale in 100,150) {
    $path = "dist/frames/windows-$scale.png"
    $before = (Get-FileHash -LiteralPath (Join-Path $trial $path) -Algorithm SHA256).Hash
    $after = (Get-FileHash -LiteralPath (Join-Path $root $path) -Algorithm SHA256).Hash
    Write-Output "scale=$scale reference=$before candidate=$after"
    if ($before -ne $after) { throw "Synthetic player frame changed at $scale%" }
}
