# Finds a Godot 4 binary for this project, downloading the pinned portable
# build into .godot-bin\ on first use. Dot-source it: . "$PSScriptRoot\godot_env.ps1"
# Override with $env:GODOT = "C:\path\to\Godot.exe".

# Native commands write warnings to stderr; "Stop" would turn those into
# terminating errors on Windows PowerShell 5.1, so only cmdlets use -ErrorAction Stop.
$ErrorActionPreference = "Continue"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$GodotVersion = (Get-Content (Join-Path $PSScriptRoot "godot_version.txt") -Raw).Trim()
$GodotBinDir = Join-Path $ProjectRoot ".godot-bin"

function Get-Godot {
    param([switch]$Console)

    if ($env:GODOT -and (Test-Path $env:GODOT)) { return $env:GODOT }

    $suffix = if ($Console) { "_console.exe" } else { ".exe" }
    $local = Join-Path $GodotBinDir "Godot_v$($GodotVersion)_win64$suffix"
    if (Test-Path $local) { return $local }

    foreach ($name in @("godot", "godot4")) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd) {
            $ver = & $cmd.Source --version 2>$null
            if ($ver -like "4.*") { return $cmd.Source }
        }
    }

    Write-Host "Godot $GodotVersion not found. Downloading portable build (about 70 MB) to .godot-bin\ ..."
    New-Item -ItemType Directory -Force -Path $GodotBinDir -ErrorAction Stop | Out-Null
    $zip = Join-Path $GodotBinDir "godot.zip"
    $url = "https://github.com/godotengine/godot/releases/download/$GodotVersion/Godot_v$($GodotVersion)_win64.exe.zip"
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ProgressPreference = "SilentlyContinue"
    Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing -ErrorAction Stop
    Expand-Archive -Path $zip -DestinationPath $GodotBinDir -Force -ErrorAction Stop
    Remove-Item $zip
    if (-not (Test-Path $local)) { throw "Download finished but $local is missing." }
    return $local
}

function Invoke-GodotImport {
    param([string]$Godot)
    # First run (or after pulling new assets) needs an import pass so class
    # names, fonts and .uid files are known before running headless.
    & $Godot --headless --path $ProjectRoot --import 2>&1 | Out-Null
}
