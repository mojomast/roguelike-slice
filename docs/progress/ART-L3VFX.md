# ART-L3VFX Progress Note

## What Is Done
- Created procedural Level 3 (Crimson Vein) VFX flipbook generator `assets/level3/build_vfx.py` (deterministic fixed `SEED = 3719`, data-driven `ASSETS`, `STYLE`, and `BUILDERS` tables, reusing Level 3 blood palette and PNG/contact-sheet helpers from `assets/level3/build_bullets.py` and `assets/level3/build_enemies.py`).
- Generated all six organic blood-style 8-bit RGBA animation strips (wet crimson and dark maroon, glossy blood droplets, cell-membrane rings, pale plasma highlights, additive-friendly bright cores, transparent background, subject centred per frame, grow/peak/fade animation):
  - `assets/level3/explosion_small_strip8.png` (512x64, 8 frames of 64x64)
  - `assets/level3/explosion_large_strip10.png` (1280x128, 10 frames of 128x128)
  - `assets/level3/impact_spark_strip4.png` (128x32, 4 frames of 32x32)
  - `assets/level3/smoke_puff_strip6.png` (384x64, 6 frames of 64x64)
  - `assets/level3/shockwave_ring_strip6.png` (768x128, 6 frames of 128x128)
  - `assets/level3/muzzle_flash_strip3.png` (96x32, 3 frames of 32x32, pointing right +X)
- Generated `assets/level3/vfx_contact.png` (1400x1000) showing every strip enlarged on a dark background.
- Created `tests/assets/test_level3_vfx.py` checking every PNG for exact size, 8-bit RGBA format, transparent strip and per-frame corners, non-empty frames, last frame alpha sum lower than peak frame alpha sum, and `keys_resolve` verifying `<key>_strip<N>.png` resolution under `assets/level3/` and exact strip-count agreement with `data/art/level1_keys.tres`.

## Test Results
- `timeout 900 python3 -m unittest tests.assets.test_level3_vfx -v`:
  - Ran 2 tests (`test_sizes_and_format`, `test_keys_resolve`) in 2.856s — **OK** (2/2 passed; AC-001 `sizes_and_format` and AC-002 `keys_resolve` alias entry points also verified).
- `timeout 900 tools/run_tests.sh`:
  - Scripts: 241, Tests: 956, Passing Tests: 955, Risky/Pending: 1 (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`, headless no RenderingDevice), Asserts: 36027, Time: 262.46s — **PASSED (exit 0)**.

## What Is Left
- None. All deliverables are generated and verified; untracked Godot `.import` and unrelated `.uid` files created by the headless import pass were removed so only the 10 assigned files appear in `git status`.

## Assumptions
- `assets/level3/build_vfx.py` runs under Blender's bundled Python (`blender -b --factory-startup -noaudio -P assets/level3/build_vfx.py`), matching all other `assets/level3/build_*.py` scripts, because system `python3` in the sandbox is stdlib-only while Blender bundles `numpy`. A pure-numpy PNG fallback is included if run in a non-Blender Python environment with `numpy`.
- `SkinDef` resolves `<key>_strip<N>.png` directly under `root_dir = "res://assets/level3"` (configured in `data/art/blood_flesh.tres`) without editing `data/art/`.
