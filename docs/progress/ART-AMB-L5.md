# ART-AMB-L5 Progress Note

## What Is Done

- Added `assets/level5/ambient/build.py`, a deterministic procedural Blender
  4.5 generator using flat biomech polygon models, the Workbench renderer, an
  orthographic camera, transparent film and 5-sample anti-aliasing. Numpy is
  used only for bounded soft-glow compositing, strip packing and contact-sheet
  assembly. No network, addons or external textures are used.
- Rendered the three looping 256x32 RGBA8 strips (eight centred 32x32 frames
  each):
  - `assets/level5/ambient/ambient_a_strip.png` — small slow ember mote with a
    dark silhouette rim and subtle warm glow.
  - `assets/level5/ambient/ambient_b_strip.png` — medium bone-ash fleck with a
    gentle half-turn spin, amber inlay and teal glints.
  - `assets/level5/ambient/ambient_c_strip.png` — larger amber hive spore with
    membrane facets, orbiting hot core and stronger soft glow.
- Rendered `assets/level5/ambient/contact_sheet.png` at exactly 1600x900. It
  shows every strip at 1x and nearest-neighbour 4x over dark and mid-grey
  panels.
- Added the short art/readme note `assets/level5/ambient/NOTES.md`.
- Added `tests/assets/test_level5_ambient.py`. It re-renders into a temporary
  directory with headless Blender, checks exact PNG dimensions and RGBA8 IHDR
  format, transparent corners, a non-empty centred subject in every frame,
  dark-rim/bright-core silhouette contrast, pairwise frame differences, and
  frame-7-to-frame-0 loop closure. The unittest-discovered method is
  `test_sizes_and_format`; the exact AC-001 entry point `sizes_and_format()` is
  also present and verified.

## Render Results

- Render command: `blender -b --factory-startup -noaudio -P assets/level5/ambient/build.py`
- Wall-clock render time in this sandbox: about 3 seconds for 24 sprite frames
  plus the contact sheet.
- Two independent temp-directory renders were byte-identical for all four PNGs.
  Committed PNG SHA-256 hashes match those deterministic renders:
  - `ambient_a_strip.png`: `653d355cb16152c74ced8cb4f5ce7566437c1502f850617af5632d52bcab41ee`
  - `ambient_b_strip.png`: `c1fe3f3c44a649fd88c5e9d00235ba8cec4f7909ba32b5cc7492a00eae1dd433`
  - `ambient_c_strip.png`: `bedd0ee6d6ef012838aa0c942a5d2597353c3a3d338f8379b8848e539af6b7a8`
  - `contact_sheet.png`: `5253f31927d0414826c342c50c9b2af1344fd98e39a6e70c09639968b7f44343`

## Test Results

- `timeout 1500 python3 -m unittest tests.assets.test_level5_ambient -v`:
  **PASS** — 1 test, 0 failures, 0 errors (4.033 s, including a fresh headless
  Blender render into a temporary directory).
- Direct AC alias check: `sizes_and_format()` **PASS**.
- `LEVEL5_AMBIENT_SKIP_RENDER=1 timeout 150 python3 -m unittest tests.assets.test_level5_ambient -v`:
  **PASS** against the committed PNGs (0.173 s).
- First cold-cache `timeout 900 tools/run_tests.sh` attempt hit the outer
  900-second timeout during the long simulation section; no test failure was
  reported before the timeout. Re-running the same command after the import
  cache had been populated completed successfully.
- Second `timeout 900 tools/run_tests.sh`: **PASS** — exit code 0, 370 scripts,
  1589 tests, 1586 passing, 3 pending, 85,075 asserts, 766.119 s. The three
  pending tests are the pre-existing GPU-only Neon Storm checks in
  `tests/gpu_fx/test_neon_storm.gd` (`RenderingDevice is not available` in the
  headless sandbox). Godot also printed its usual shutdown leak/resource
  warnings after the green summary.

## What Is Left

- Nothing for this ticket. Data/scene wiring is intentionally untouched and is
  owned by a later wiring ticket.

## Assumptions and Notes

- System `python3` in this sandbox does not ship Pillow and installing new
  dependencies is forbidden. The test therefore uses Pillow when available and
  falls back to the repository's existing stdlib PNG decoder when it is not;
  exact RGBA8 IHDR validation is always performed either way.
- The exact filenames requested by the ticket do not include a numeric strip
  suffix. They are not wired yet; a later data ticket can supply the 8-frame
  count through the art key map if needed.
- Godot's import passes generated 676 untracked `.import` and `.uid` side-effect
  files. Those generated artefacts were removed after the green suite run, so
  no Godot `.import` files are part of this ticket's changes.
- The eight assigned paths are left uncommitted and marked intent-to-add only,
  so `git diff HEAD` can pick up the new files for the launcher.
