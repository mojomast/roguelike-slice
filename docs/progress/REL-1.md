# REL-1 progress: Windows export preset and export script (part a)

## Done

- `export_presets.cfg` (new): one preset named **Windows Desktop**
  (`platform="Windows Desktop"`). Release output is `build/CapsuleDrive.exe`,
  `binary_format/embed_pck=true`, `binary_format/architecture="x86_64"`, code
  signing disabled (`codesign/enable=false`, no identity/certificate/password
  keys), and the export filter excludes `tests/*`, `docs/*` and `addons/gut/*`.
  The preset declares no custom template paths, so the pinned release template is
  used.
- `tools/export.ps1` (new):
  - Dot-sources `tools/godot_env.ps1` and reuses `Get-Godot` / `$GodotVersion`
    (no duplicated Godot lookup or download logic).
  - Resolves the export-template version folder as
    `$GodotVersion -replace "-", "."` (for example `4.8-stable` -> `4.8.stable`)
    and checks for `windows_release_x86_64.exe` under Godot's per-user data dir
    (Windows `%APPDATA%\Godot`, Linux `$XDG_DATA_HOME/godot` or
    `~/.local/share/godot`, macOS `~/Library/Application Support/Godot`).
  - On missing templates, prints the expected version folder and the official
    download URL pattern
    `https://github.com/godotengine/godot/releases/download/<version>/Godot_v<version>_export_templates.tpz`,
    then exits 1.
  - Runs the import pass via `Invoke-GodotImport`, creates `build/`, removes a
    stale exe, runs
    `--headless --path <root> --export-release "Windows Desktop" build/CapsuleDrive.exe`,
    and exits non-zero when the export command fails or the exe is missing.
  - Prints the final exe path and size on success.

## Tests / checks run

- `godot --headless --path . --import` -> exit 0, no errors; the new
  `export_presets.cfg` parsed cleanly and no import errors were reported.
- Attempted `godot --headless --path . --export-release "Windows Desktop" build/CapsuleDrive.exe`
  -> exit 1, but the only errors were the missing release/debug templates at
  `<Godot data dir>/export_templates/4.8.stable/`. This confirms the
  preset is recognized by name and that the real template folder is `4.8.stable`,
  matching the script's lookup.
- `godot --headless --path . --export-pack "Windows Desktop" build/check.pck`
  -> exit 0 (the packer does not need templates). Inspecting the PCK strings
  showed `res://tests/` and `res://docs/` absent; only the
  `res://addons/gut/plugin.cfg` reference remains because `project.godot` lists
  it as an editor plugin. No GUT scripts are packed. `build/check.pck` was
  deleted afterwards.
- `timeout 900 tools/run_tests.sh` -> **exit 0, all green**:
  `Scripts 54, Tests 197, Passing Tests 197, Asserts 1820`.
- AC-001: `export_presets.cfg` parses on import and defines one Windows Desktop
  preset with embedded PCK (`export_presets.cfg::preset`).
- AC-002: suite stays green (`tools/run_tests.sh::all`, counts above).

## What could not be run here

- The actual export: this sandbox has no Godot 4.8 export templates and no
  network, so `tools/export.ps1` cannot complete a real build. The preset and the
  expected template path were verified with the CLI as described above.
- `tools/export.ps1` under PowerShell: `pwsh`/`powershell` is not installed in
  this Linux sandbox, so only a static review was possible. It follows the same
  dot-source pattern and `$LASTEXITCODE`/`$ErrorActionPreference` conventions as
  `tools/play.ps1` and `tools/run_tests.ps1`.

## What the release workflow (not in this lease) needs from this preset/script

- **Exe path:** `build/CapsuleDrive.exe` (embedded PCK, single file).
- **Export templates version folder:** `4.8.stable` (from `tools/godot_version.txt`
  value `4.8-stable`; download artifact
  `Godot_v4.8-stable_export_templates.tpz`). Install it to the runner's Godot data
  dir before calling the script; the script exits 1 with the download URL if it is
  absent.
- **Build command:** `powershell -ExecutionPolicy Bypass -File tools\export.ps1`
  (run from the repo root; it imports first, then exports release to the exe path).
- **Smoke command:** `build\CapsuleDrive.exe --headless --quit-after 120 -- --autoplay --seed=7`
  and fail the workflow if that process exits non-zero or the exe is missing.

## Left / assumptions

- `.github/workflows/release.yml` is **out of scope** for this lease (separate
  high-risk step); it must be created by the follow-up ticket.
- Assumes the release job runs on `windows-latest` with the pinned Godot 4.8 editor
  available via `tools/godot_env.ps1` (`$GODOT`, `.godot-bin\`, or PATH) and
  installs the templates to `%APPDATA%\Godot\export_templates\4.8.stable`.
- Template presence is detected by `windows_release_x86_64.exe`, the file Godot's
  CLI reported it looks for. A custom template path is intentionally not used.
- `build/` is already gitignored, so no artifacts are committed.
