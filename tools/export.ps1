# Exports the Windows Desktop build to build\ShottyPewPew2.exe using the pinned
# Godot version. Run it from anywhere:
#   powershell -ExecutionPolicy Bypass -File tools\export.ps1
# Reuses tools\godot_env.ps1 for the Godot lookup and the import pass. Export
# templates for the pinned version must already be installed; the script prints
# the official download URL and exits 1 if they are missing.

$ErrorActionPreference = "Continue"

. "$PSScriptRoot\godot_env.ps1"

$PresetName = "Windows Desktop"
$ExeRel = "build/ShottyPewPew2.exe"
$ExePath = Join-Path $ProjectRoot $ExeRel
$VersionFolder = $GodotVersion -replace "-", "."

function Get-ExportTemplateDir {
    # Godot keeps templates in its per-user data directory:
    #   Windows: %APPDATA%\Godot\export_templates\<version>
    #   Linux:   $XDG_DATA_HOME/godot (or ~/.local/share/godot)
    #   macOS:   ~/Library/Application Support/Godot
    $roots = @()
    if ($env:APPDATA) { $roots += (Join-Path $env:APPDATA "Godot") }
    if ($env:XDG_DATA_HOME) { $roots += (Join-Path $env:XDG_DATA_HOME "godot") }

    $homeDir = $env:USERPROFILE
    if (-not $homeDir) { $homeDir = $env:HOME }
    if ($homeDir) {
        $roots += (Join-Path $homeDir ".local/share/godot")
        $roots += (Join-Path $homeDir "Library/Application Support/Godot")
    }

    foreach ($root in $roots) {
        $candidate = Join-Path (Join-Path $root "export_templates") $VersionFolder
        if (Test-Path (Join-Path $candidate "windows_release_x86_64.exe")) {
            return $candidate
        }
    }
    return $null
}

if (-not (Test-Path (Join-Path $ProjectRoot "export_presets.cfg"))) {
    Write-Host "export_presets.cfg is missing from $ProjectRoot." -ForegroundColor Red
    exit 1
}

$templateDir = Get-ExportTemplateDir
if (-not $templateDir) {
    $downloadUrl = "https://github.com/godotengine/godot/releases/download/$GodotVersion/Godot_v${GodotVersion}_export_templates.tpz"
    Write-Host "Godot $GodotVersion export templates are not installed." -ForegroundColor Red
    Write-Host "Expected version folder: export_templates\$VersionFolder"
    Write-Host "Download: $downloadUrl"
    Write-Host "Install them from Editor > Manage Export Templates, or extract the"
    Write-Host ".tpz into <Godot data dir>\export_templates\$VersionFolder, then retry."
    exit 1
}

$godot = Get-Godot
Write-Host "Using $godot"
Write-Host "Export templates: $templateDir"

# Import once so class names, fonts and .uid files are registered before export.
Invoke-GodotImport -Godot $godot

New-Item -ItemType Directory -Force -Path (Split-Path $ExePath) -ErrorAction Stop | Out-Null
if (Test-Path $ExePath) { Remove-Item $ExePath -Force }

$code = 1
Push-Location $ProjectRoot
try {
    # Piping to Out-Host makes PowerShell wait for the Godot GUI-subsystem exe; without it the
    # script moves on while the export is still running and checks for a file that is not there yet.
    & $godot --headless --path $ProjectRoot --export-release $PresetName $ExeRel 2>&1 | Out-Host
    $code = $LASTEXITCODE
} finally {
    Pop-Location
}

if ($code -ne 0) {
    Write-Host "Export failed (exit $code)." -ForegroundColor Red
    exit $code
}

if (-not (Test-Path $ExePath)) {
    Write-Host "Export finished but $ExeRel was not created." -ForegroundColor Red
    exit 1
}

$sizeMb = [math]::Round((Get-Item $ExePath).Length / 1MB, 1)
Write-Host "Exported $ExeRel ($sizeMb MB)." -ForegroundColor Green
exit 0
