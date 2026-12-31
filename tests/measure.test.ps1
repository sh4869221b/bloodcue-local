#requires -Version 7.3
# Exercise the actual Measure.ps1 command on the Linux runner. Only its
# child is synthetic. The ZIP test separately checks real playback.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$script = Join-Path $PSScriptRoot '../Measure.ps1'
$work = [IO.Directory]::CreateTempSubdirectory('BloodCue-Measure-').FullName
$previous = $env:TMPDIR
try {
    $env:TMPDIR = $work
    $exe = Join-Path $work 'player'
    $file = Join-Path $work '試験 extra.mp4'
    [IO.File]::WriteAllText($file, 'synthetic')
    $previousRun = [IO.Directory]::CreateDirectory((Join-Path $work 'BloodCueMeasure-previous')).FullName
    $keep = Join-Path $previousRun 'keep.txt'
    [IO.File]::WriteAllText($keep, 'previous')
    [IO.File]::WriteAllText((Join-Path $work 'COMMIT.txt'), ('a' * 40))
    $stub = @'
#!/usr/bin/python3
import json, os, sys
from pathlib import Path
root = Path.cwd()
mode = (root / "mode").read_text()
demo = mode in ("demo", "underrun")
assert len(sys.argv) == 4 and sys.argv[1] == "--profile-dir"
assert sys.argv[3] == ("--demo" if demo else str(root / "試験 extra.mp4"))
profile = Path(sys.argv[2])
assert profile.parent == root and profile.name.startswith("BloodCueMeasure-")
state = profile / "NiconeonBlood"
settings = json.loads((state / "settings.json").read_bytes())
assert settings["offline"] is True and settings["fps"] == (120 if demo else 30)
assert settings["avoid_overlap"] is (mode == "file")
assert json.loads((state / "file-panel.json").read_bytes())["show"] is False
if not demo:
    (state / "file-panel.json").write_text(json.dumps({"last_path": sys.argv[3]}))
    (state / "link").symlink_to(root / "BloodCueMeasure-previous", target_is_directory=True)
assert os.environ["BLOOD_TRACE"] == os.environ["BLOOD_NATIVE_READER"] == "1"
assert os.environ["BLOOD_POC_SECONDS"] == "5"
assert os.environ["BLOOD_POC_SPEED"] == ("2" if demo else "1.25")
assert os.environ["BLOOD_POC_COMMENTS"] == ("1" if demo else "0")
print("event=start media_ms=0 profile=private")
print("video=CPU")
print("picture=staged width=480 height=270 matrix=1 range=2")
if mode == "failed":
    sys.exit(7)
if mode == "incomplete":
    sys.exit(0)
fields = ("length_ms=16000 presents=50 uploaded=51 p95_ms=2 peak_lag_ms=1 "
          f"comment_frames=50 visible_max=1 cues={12 if demo else 0}")
if demo:
    print(f"event=tick audio_master=true played=200 underruns={int(mode == 'underrun')} elapsed_ms=100")
    for end in (8000, 9200):
        print(f"event=end media_ms=16000 elapsed_ms={end} rate_pct=200 {fields}")
print(f"event=close media_ms=6250 elapsed_ms=5000 rate_pct=125 {fields}")
'@
    [IO.File]::WriteAllText($exe, $stub)
    & chmod +x $exe
    if ($LASTEXITCODE -ne 0) { throw 'Failed to prepare the measurement fixture' }
    foreach ($mode in 'file','demo','silent','underrun','incomplete','failed') {
        [IO.File]::WriteAllText((Join-Path $work 'mode'), $mode)
        $out = Join-Path $work $mode
        $demo = $mode -in 'demo','underrun'
        $params = if ($demo) { @{ Demo=$true; Speed=2; CommentFPS=120 } } else {
            @{ Video=$file; Speed=1.25; CommentFPS=30; NoComments=$true; AvoidOverlap=($mode -eq 'file') }
        }
        $expected = switch ($mode) {
            'incomplete' { 'Expected a single complete*' }
            'silent' { 'Expected active sound*' }
            'underrun' { 'Expected active sound*' }
            'failed' { 'The player did not exit normally*' }
        }
        try {
            & $script @params -Seconds 5 -Exe $exe -OutDir $out -RequireAudio:($mode -ne 'file') | Out-Null
        } catch {
            if (!$expected -or $_.Exception.Message -notlike $expected) { throw }
            Write-Output "measure=$mode rejected"
            continue
        } finally {
            $profiles = @(Get-ChildItem -LiteralPath $work -Directory -Force -Filter 'BloodCueMeasure-*')
            if ($profiles.Count -ne 1 -or [IO.File]::ReadAllText($keep) -cne 'previous' -or
                [IO.File]::ReadAllText($file) -cne 'synthetic' -or !(Get-ChildItem -LiteralPath $out -Filter '*.log')) {
                throw "Unexpected profile cleanup or lost output for $mode"
            }
        }
        if ($expected) { throw "Accepted an invalid $mode session" }
        $json = Get-Content -Raw -LiteralPath (Get-ChildItem -LiteralPath $out -Filter '*.json').FullName
        $summary = $json | ConvertFrom-Json
        if ($json -match '試験|private|[/\\]|\.mp4' -or $summary.schema_version -ne 1 -or
            $summary.commit -cne ('a' * 40) -or $summary.input_kind -cne $mode -or
            $summary.configured_fps -ne $params.CommentFPS -or $summary.avoid_overlap -ne (!$demo) -or
            $summary.audio_active -ne $demo -or $summary.end_reached -ne $demo -or
            $summary.rate_pct -ne ($params.Speed * 100) -or $summary.observed_speed -ne $params.Speed -or
            $summary.cues -ne $(if ($demo) { 12 } else { 0 }) -or
            $summary.width -ne 480 -or $summary.height -ne 270 -or $summary.video -cne 'CPU') {
            throw "Invalid $mode summary"
        }
        Write-Output "measure=$mode accepted"
    }
} finally {
    $env:TMPDIR = $previous
    [IO.Directory]::Delete($work, $true)
}
