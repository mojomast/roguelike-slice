# ART-SEN Progress Note: `enemy_sentinel` (Level 1 Neon + Level 2 Hard-Surface Pixel)

## What is done
- Added procedural Blender 4.5 build script `assets/level1/extras/build_b22s.py` (imports `neon_style` and `extras_build` without editing existing scripts) and rendered `assets/level1/extras/enemy_sentinel.png` (96x72, RGBA 8-bit, transparent background, facing `+X` like `enemy_sniper`).
- Added procedural Blender 4.5 build script `assets/level2/build_b22s.py` (imports `assets/level2/build.py` and its `hardsurface_pixel` helper module without editing existing scripts) and rendered:
  - `assets/level2/enemy_sentinel.png` (96x72, RGBA 8-bit, transparent background, facing `+X` like `enemy_sniper`)
  - `assets/level2/b22s_contact.png` (960x480 side-by-side contact sheet comparing Level 1 neon synthwave and Level 2 hard-surface pixel sentinels at 1x and 3x).
- Added stdlib-only acceptance tests in `tests/assets/test_b22s_art.py` covering AC-001 (`sizes_and_format`) and AC-002 (`keys_resolve`).

## Render notes
- **Silhouette & orientation**: Heavy armored mini-gunship facing right (`+X`), matching `enemy_sniper`:
  - Broad, boxy-chamfered armored gunship hull reinforced with dorsal and ventral armor sponsons.
  - Thick layered side armor plating slab protruding on the flank with recessed armor seams, horizontal reinforcement ribs, and a glowing central reactor vent.
  - Armored forward sensor visor on the upper-forward brow (`+X`).
  - Heavy forward turret mantlet mounting a triple-barrel cannon array (three parallel forward barrels with the center barrel slightly extended and bright muzzle tips) balanced aft by dual heavy rear thruster nozzles (`-X`).
- **Level 1 (`assets/level1/extras/build_b22s.py`)**:
  - Engine: `BLENDER_EEVEE_NEXT`, 4 samples, orthographic side camera (`frame_w = 2.88`, exact 4:3 framing for 96x72), `FOG_GLOW` compositor glare, fixed `SEED = 2201`.
  - Output metrics: `96x72`, RGBA 8-bit, `clear = 0.533`, `solid = 0.282`, corners `(0, 0, 0, 0)`, subject bbox `(6, 7, 89, 64)`, center `(0.495, 0.493)`.
- **Level 2 (`assets/level2/build_b22s.py`)**:
  - Engine: `BLENDER_EEVEE_NEXT`, 1 sample at `pixel_scale = 0.25` (24x18 upscaled 4x nearest-neighbor to 96x72), orthographic side camera with auto-bounds (`margin = 1.10`), fixed `SEED = 2202`.
  - Tuned vertical barrel spacing (`z = +0.72, 0.00, -0.72`) and middle barrel Z thickness (`0.38`) with the breech collar pulled back to the turret face so all three barrels and the empty air gaps between them read crisply at 24x18 resolution without merging or subpixel-culling.
  - Output metrics: `96x72`, RGBA 8-bit, `clear = 0.560`, `solid = 0.440`, corners `(0, 0, 0, 0)`, subject bbox `(4, 8, 91, 63)`, center `(0.495, 0.493)`.
- **Contact sheet (`assets/level2/b22s_contact.png`)**:
  - `960x480` RGBA 8-bit (`solid = 1.000`), two side-by-side dark review panels showing Level 1 (left) and Level 2 (right) at 3x (`288x216`, top) and 1x (`96x72`, bottom).

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_b22s_art -v`:
  - **2/2 passed** in 0.159s (`test_sizes_and_format` / `sizes_and_format`, `test_keys_resolve` / `keys_resolve`).
- `timeout 900 tools/run_tests.sh`:
  - **441/442 passing, 1 pending/risky** (pre-existing pending test `tests/levels/test_stage_1_b18_hookup.gd::test_stage_1_has_splitter_and_lancer_waves`, see `docs/progress/HOOK-5A.md`), 122 scripts, 10620 asserts, 0 failures, exit code 0 (67.871s).
- Removed untracked Godot `*.import` files created during headless import so only the 7 assigned files appear in `git status`.

## What is left
- None for ART-SEN.

## Assumptions
- `enemy_sentinel.png` is discovered automatically via `search_dirs` in `data/art/neon_synthwave.tres` (`res://assets/level1/extras`) and `data/art/hardsurface_pixel.tres` (`res://assets/level2`) without editing shared `.tres` or asset-list files.
