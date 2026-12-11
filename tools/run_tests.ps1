# Runs the GUT suite headless on Windows. Exit code 0 = all tests passed.
#   powershell -ExecutionPolicy Bypass -File tools\run_tests.ps1
# Extra arguments are passed to GUT, e.g. -gselect=test_round_sim.gd
. "$PSScriptRoot\godot_env.ps1"
$godot = Get-Godot -Console

Write-Host "Using $godot"
Invoke-GodotImport -Godot $godot
New-Item -ItemType Directory -Force -Path (Join-Path $ProjectRoot "test_results") | Out-Null

& $godot --headless --path $ProjectRoot -s addons/gut/gut_cmdln.gd @args
$code = $LASTEXITCODE
if ($code -eq 0) { Write-Host "All tests passed." -ForegroundColor Green }
else { Write-Host "Tests failed (exit $code)." -ForegroundColor Red }
exit $code
