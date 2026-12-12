# REL-1B progress: Draft Windows release workflow

## Done

- `tools/release/release.yml.draft` (new, since promoted to `.github/workflows/release.yml`): GitHub Actions workflow with the
  exact contents intended for `.github/workflows/release.yml` (kept out of
  `.github/` so activating CI remains an explicit human step).
  - Triggers on `push` of `v*` tags and `workflow_dispatch`.
  - Declares top-level `permissions: contents: write` only.
  - Runs on `windows-latest` with pinned action major versions
    (`actions/checkout@v5`, `actions/cache@v4`, `softprops/action-gh-release@v2`).
  - Reads the pinned Godot version dynamically from `tools/godot_version.txt`
    (no hardcoded version string or template folder) and derives the export
    template folder (`-` replaced with `.`).
  - Downloads the pinned win64 Godot editor (`Godot_v<ver>_win64.exe.zip`) and
    export templates (`Godot_v<ver>_export_templates.tpz`) from
    `godotengine/godot-builds` GitHub releases, sets `GODOT` in `GITHUB_ENV`,
    and installs the templates into `%APPDATA%\Godot\export_templates\<folder>`
    (verifying `windows_release_x86_64.exe` is present).
  - Runs `powershell -ExecutionPolicy Bypass -File tools\export.ps1`, asserts
    `build\CapsuleDrive.exe` exists, and smoke-runs
    `build\CapsuleDrive.exe --headless --quit-after 120 -- --autoplay --seed=7`,
    failing the job on non-zero exit.
  - Compresses `build\CapsuleDrive.exe` into `build\CapsuleDrive-windows-x86_64.zip`
    and attaches it to the GitHub Release for `v*` tags using
    `softprops/action-gh-release@v2` with `secrets.GITHUB_TOKEN` only (no code
    signing, no additional secrets).
- `tests/tools/test_release_workflow.py` (new): standard-library `unittest`
  contract suite (no PyYAML required) implementing:
  - `test_triggers_on_v_tags`
  - `test_runs_on_windows`
  - `test_downloads_pinned_godot_version`
  - `test_smoke_run_and_exe_check`
  - `test_no_secrets_beyond_github_token`
- `tests/tools/__init__.py` was not needed because `python3 -m unittest`
  (Python 3.12) resolves `tests.tools.test_release_workflow` and discovers tests
  under `tests/tools` without it.

## Tests / checks run

- `timeout 120 python3 -m unittest tests.tools.test_release_workflow -v` ->
  **exit 0**, `Ran 5 tests in 0.001s — OK`:
  - `test_triggers_on_v_tags` ... ok
  - `test_runs_on_windows` ... ok
  - `test_downloads_pinned_godot_version` ... ok
  - `test_smoke_run_and_exe_check` ... ok
  - `test_no_secrets_beyond_github_token` ... ok
- `timeout 900 tools/run_tests.sh` -> **exit 0, all green**:
  `Scripts 79, Tests 315, Passing Tests 315, Asserts 3850, Time 44.444s`.

## What is left

- Done (Dec 11, 2026, approved by Kyle): the draft was moved unchanged to
  `.github/workflows/release.yml`, so `v*` tag pushes now run the release job.
  The tests in `tests/tools/test_release_workflow.py` read the live path.
- End-to-end execution of the workflow on a real `windows-latest` runner with
  network access could not be run in this offline Linux sandbox; once activated,
  a `workflow_dispatch` run can validate the build, export, smoke-run, and zip
  packaging without publishing a tag release.

## Assumptions

- `godotengine/godot-builds` publishes both `Godot_v<ver>_win64.exe.zip` and
  `Godot_v<ver>_export_templates.tpz` under `releases/download/<ver>/`, and the
  `.tpz` archive unpacks its template binaries under a top-level `templates/`
  folder.
- On `workflow_dispatch` runs (no `v*` tag), the `Attach zip to GitHub Release`
  step is skipped via `if: startsWith(github.ref, 'refs/tags/v')` so manual
  dry-runs succeed cleanly.
- `tools/export.ps1` honors `$env:GODOT` (via `tools/godot_env.ps1`) and reads
  export templates from `%APPDATA%\Godot\export_templates\<version_folder>`.
