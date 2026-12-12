# Progress Note: ART-B16N

## Status
Complete. All assigned neon synthwave art assets, headless Blender build script, contact sheet, and acceptance tests have been created and verified.

## What Is Done
- Created `assets/level1/extras/build_b16.py`:
  - Imports shared palette, camera, geometry, material, and compositing helpers from `assets/level1/_shared/neon_style.py`, `assets/level1/_shared/level1_assets.py`, and `assets/level1/extras/build.py` without modifying any existing scripts or `.tres` files.
  - Procedural Blender 4.5 LTS (`BLENDER_EEVEE_NEXT`, 4 TAA samples, orthographic side camera facing `+X`, transparent RGBA 8-bit PNG output, Fog Glow compositor glare, deterministic geometry with no external textures or addons).
- Rendered assets into `assets/level1/extras/`:
  - `enemy_stalker.png` (80x64, RGBA 8-bit): hunched predatory hunter drone facing `+X` (matching `enemy_sniper`) with dark indigo carapace, magenta/cyan neon trim, dorsal crest, ventral stabilizer keel, single glowing targeting eye in the forward brow, twin forward cyan/white barrels, and rear thruster plume. Clear ratio 0.571, solid ratio 0.147, bbox `(5, 6)-(74, 56)`, center `(0.494, 0.484)`.
  - `boss_overseer.png` (320x320, RGBA 8-bit): floating eye-fortress facing `+X` with octagonal core hull, ring of 8 segmented magenta/cyan armor plates, forward prow brow fins, two tethered dorsal/ventral flanking weapon pods with forward emitter barrels, rear engine vents, and a giant central recessed layered iris eye with vertical white-hot pupil. Clear ratio 0.607, solid ratio 0.181, bbox `(29, 26)-(291, 293)`, center `(0.500, 0.498)`.
  - `boss_overseer_core.png` (64x64, RGBA 8-bit): centered glowing iris core with dark armored bezel, 8 magenta radial notches, layered violet/magenta/orange iris rings, cyan radial filament spokes, and bright white vertical-slit pupil. Clear ratio 0.458, solid ratio 0.397, bbox `(5, 5)-(58, 58)`, center `(0.492, 0.492)`.
  - `b16_contact.png` (1600x900, RGBA 8-bit): synthwave dark gradient + grid contact sheet displaying all three sprites (`enemy_stalker` at 4.5x, `boss_overseer_core` at 4.5x, and `boss_overseer` at 2.25x).
- Created `tests/assets/test_b16_neon_art.py`:
  - Verifies `build_b16.py` renders all assets cleanly via headless Blender into a temp directory (`test_sizes_and_format` / `sizes_and_format` for AC-001): exact pixel sizes, 8-bit RGBA, transparent background and corners, non-empty centered subjects, and contact sheet bounds.
  - Verifies `data/art/neon_synthwave.tres` `search_dirs` resolve all three sprite keys to the rendered PNGs in `assets/level1/extras/` (`test_keys_resolve` / `keys_resolve` for AC-002).
- Cleaned untracked Godot `.import` files generated during the headless GUT import pass so only the 7 assigned files appear in `git status`.

## Test Results
1. `timeout 1500 python3 -m unittest tests.assets.test_b16_neon_art -v`
   - **Result:** PASS (`Ran 2 tests in 13.959s — OK`; both `test_sizes_and_format` and `test_keys_resolve` passed, including fresh headless Blender render).
   - Direct alias check (`sizes_and_format()`, `keys_resolve()`): PASS.
2. `timeout 900 tools/run_tests.sh`
   - **Result:** PASS (exit 0; 106 scripts, 394 tests, 393 passing, 1 pre-existing pending test in `tests/levels/test_mid_boss_stages.gd` per `docs/progress/HOOK-3.md`, 9166 asserts, 55.995s).

## What Is Left
- None.

## Assumptions
- `assets/level1/extras` is already listed in `data/art/neon_synthwave.tres` `search_dirs`, so no `.tres` edits are required.
- All three sprites use the shared `neon_style.py` palette and `+X` facing convention matching `enemy_sniper` and `boss_dreadnought`.
