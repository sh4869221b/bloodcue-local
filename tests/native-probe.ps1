#requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{64}$')][string]$Sha256
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$path = (Resolve-Path (Join-Path $PSScriptRoot '../dist/BloodCueLocalProbe.exe')).Path
if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $Sha256) {
    throw 'Native integration executable does not match the build.'
}
$trial = Join-Path ([IO.Path]::GetTempPath()) ('BloodCueLocalProbe-' + [guid]::NewGuid().ToString('N'))
. (Join-Path $PSScriptRoot '../bloodcue-core/tests/login-storage.ps1')
# The Local color bars and the clip packaged from Core must be siblings.
# Stage only known synthetic files in this run's private directory.
$clips = Join-Path $trial 'testdata'
[void][IO.Directory]::CreateDirectory($clips)
foreach ($name in 'silent.mp4','bars-480x270-smpte170m-tv.mp4','bars-640x360-smpte170m-pc.mp4',
                  'bars-1920x1080-bt709-tv.mp4','bars-1080x1920-bt709-pc.mp4') {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "../testdata/$name") -Destination $clips
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '../bloodcue-core/testdata/sync.mp4') -Destination $clips
$isolated = Join-Path $trial 'NiconeonBlood'
[void][IO.Directory]::CreateDirectory($isolated)
$shared = Join-Path $trial 'original.json'
[IO.File]::WriteAllText($shared, 'synthetic')
$null = New-Item -ItemType HardLink -Path (Join-Path $isolated 'shared.json') -Target $shared
# A junction and its harmless destination stay inside this new test tree.
# inspect_tree must look inside a hidden directory and reject the junction.
$inner = [IO.Directory]::CreateDirectory((Join-Path $isolated 'guard\sub'))
$destination = [IO.Directory]::CreateDirectory((Join-Path $trial 'synthetic-link-destination'))
$link = New-Item -ItemType Junction -Path (Join-Path $inner.FullName 'hidden') -Target $destination.FullName
$inner.Attributes = $inner.Attributes -bor [IO.FileAttributes]::Hidden
$start = [Diagnostics.ProcessStartInfo]::new()
foreach ($key in @($start.Environment.Keys)) {
    if ($key -match '^BLOOD(CUE)?_') { [void]$start.Environment.Remove($key) }
}
$start.Environment['BLOODCUE_PROBE_SHARED'] = '1'
$start.Environment['BLOODCUE_TEST_VOICE'] = '1'
$start.FileName = $path
$start.UseShellExecute = $false
$start.RedirectStandardOutput = $true
$start.RedirectStandardError = $true
$start.ArgumentList.Add('--profile-dir')
$start.ArgumentList.Add($trial)
$start.ArgumentList.Add((Resolve-Path (Join-Path $clips 'silent.mp4')).Path)
$p = [Diagnostics.Process]::Start($start)
$out = $p.StandardOutput.ReadToEndAsync()
$err = $p.StandardError.ReadToEndAsync()
try {
    if (-not $p.WaitForExit(200000)) { throw 'Native integration timeout' }
    $trace = $out.GetAwaiter().GetResult()
    $trace -split '\r?\n' | Where-Object { $_ -cmatch '^probe=[a-zA-Z0-9_-]+$' } | Write-Output
    if ($p.ExitCode -ne 0) { throw "Native integration failed, exit code $($p.ExitCode)" }
    if ([IO.File]::ReadAllText($shared) -cne 'synthetic') { throw 'Modified a shared file' }
    foreach ($marker in @('complete','profile-hardlink-refused','exclusive-atomic-replace-ok',
                          'missing-size-and-invalid-document-safe','com-handlers-ok','sync-pcm-2x-ok',
                          'context-row-preserved-selection-and-generation-ok','deactivate-rearms-cancel-ok',
                          'folder-menu-only-and-cancel-ok','mixed-confirm-cancel-and-selection-ok',
                          'file-only-default-cancel-ok','changed-item-retained','held-and-cancelled-retained',
                          'temporary-file-permanent-ok','file-actions-ok','recycle-same-id-ok',
                          'refused-seek-preserves-frame','full-hd-pixel-stripes-and-portrait-ok','sdr-bars-all-28-ok',
                          'shell-cancel-and-playback-ok','exit-during-shell-ok','escape-before-video-release-ok',
                          'playing-file-confirmed-permanent-ok','playing-file-confirmed-recycle-ok',
                          'replaced-folder-rejected-neighbor-ok','two-folders-recycled-ok',
                          'hidden-junction-declined-ok','folder-mixed-partial-and-unrelated-video-ok',
                          'locked-nested-video-stopped-folder-intact','folder-playing-released-recycled-neighbor-ok')) {
        if ($trace -cnotmatch "(?m)^probe=$marker\r?$") { throw "Missing native check $marker" }
    }
    if ($trace -cnotmatch '(?m)^probe=backbuffer-150-caption-[1-9][0-9]+-heatmap-ok\r?$') {
        throw 'Missing caption and heatmap pixels'
    }
    if ($trace -cmatch '(?m)^probe=voice-endpoint-unavailable\r?$') {
        Write-Warning 'No XAudio2 endpoint. Decoded PCM is checked separately.'
    } elseif ($trace -cnotmatch '(?m)^probe=voice-switch-and-rollback-ok\r?$' -or
              $trace -cnotmatch '(?m)^probe=refused-seek-kept-audio\r?$') {
        throw 'XAudio2 voice checks did not complete'
    }
    Assert-LoginStorage $isolated
} finally {
    if (-not $p.HasExited) { $p.Kill($true); $p.WaitForExit() }
    $p.Dispose()
}

# WM_CLOSE must exit after the real COM/MF cleanup while paused on a full-HD texture.
$start = [Diagnostics.ProcessStartInfo]::new()
$start.FileName = $path
$start.UseShellExecute = $false
$start.RedirectStandardOutput = $true
$start.RedirectStandardError = $true
foreach ($key in @($start.Environment.Keys)) {
    if ($key -match '^BLOOD(CUE)?_') { [void]$start.Environment.Remove($key) }
}
$start.Environment['BLOODCUE_CHECK_CLOSE'] = '1'
$start.ArgumentList.Add('--profile-dir')
$start.ArgumentList.Add((Join-Path $trial "BloodCueLocalProbe-Exit"))
$start.ArgumentList.Add((Resolve-Path (Join-Path $clips 'bars-1920x1080-bt709-tv.mp4')).Path)
$p = [Diagnostics.Process]::Start($start)
$out = $p.StandardOutput.ReadToEndAsync()
$err = $p.StandardError.ReadToEndAsync()
try {
    if (-not $p.WaitForExit(45000)) { throw 'Paused exit timed out' }
    $trace = $out.GetAwaiter().GetResult()
    if ($p.ExitCode -ne 0 -or $trace -notmatch '(?m)^probe=paused-exit-ok\r?$') {
        throw "Paused exit failed, exit code $($p.ExitCode)"
    }
    Write-Output "probe=paused-exit-ok"
} finally {
    if (-not $p.HasExited) { $p.Kill($true); $p.WaitForExit() }
    $p.Dispose()
}
