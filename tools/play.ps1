# Launches the game (or the editor with -Editor), e.g.
#   .\tools\play.ps1 -Film -Seed 7 -Autoplay
#   .\tools\play.ps1 -Film -Autoplay -Seed 7 -Movie captures\run.avi   # Movie Maker, locked 60 fps
#   .\tools\play.ps1 -Skin <style-folder> -Compat                         # audition art on the fallback renderer
#   .\tools\play.ps1 -Film -Autoplay -Level level_1                       # start at a level from data/levels
param(
    [switch]$Editor,
    [switch]$Film,
    [switch]$Autoplay,
    [int]$Seed = -1,
    [string]$Skin = "",
    [switch]$Compat,
    [string]$Movie = "",
    [string]$Level = ""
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
if ($Compat) { $engineArgs += @("--rendering-method", "gl_compatibility") }
if ($Movie -ne "") {
    $moviePath = if ([System.IO.Path]::IsPathRooted($Movie)) { $Movie } else { Join-Path $ProjectRoot $Movie }
    New-Item -ItemType Directory -Force -Path (Split-Path $moviePath) | Out-Null
    $engineArgs += @("--write-movie", "`"$moviePath`"", "--fixed-fps", "60")
}
$userArgs = @()
if ($Film) { $userArgs += "--film" }
if ($Autoplay) { $userArgs += "--autoplay" }
if ($Seed -ge 0) { $userArgs += "--seed=$Seed" }
if ($Skin -ne "") { $userArgs += "--skin=$Skin" }
if ($Level -ne "") { $userArgs += "--level=$Level" }
if ($userArgs.Count -gt 0) { $engineArgs += @("--") + $userArgs }

Start-Process -FilePath $godot -ArgumentList $engineArgs
