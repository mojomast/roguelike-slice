# Launches the game (or the editor with -Editor). Extra args go to the game,
# e.g.  .\tools\play.ps1 -Film -Seed 1234 -Autoplay
param(
    [switch]$Editor,
    [switch]$Film,
    [switch]$Autoplay,
    [int]$Seed = -1
)

. "$PSScriptRoot\godot_env.ps1"
$godot = Get-Godot

if (-not (Test-Path (Join-Path $ProjectRoot ".godot"))) {
    Write-Host "First launch: importing project..."
    Invoke-GodotImport -Godot $godot
}

if ($Editor) {
    Start-Process -FilePath $godot -ArgumentList @("--path", "`"$ProjectRoot`"", "--editor")
    exit 0
}

$engineArgs = @("--path", "`"$ProjectRoot`"")
if ($Film) { $engineArgs += @("--resolution", "1920x1080") }
$userArgs = @()
if ($Film) { $userArgs += "--film" }
if ($Autoplay) { $userArgs += "--autoplay" }
if ($Seed -ge 0) { $userArgs += "--seed=$Seed" }
if ($userArgs.Count -gt 0) { $engineArgs += @("--") + $userArgs }

Start-Process -FilePath $godot -ArgumentList $engineArgs
