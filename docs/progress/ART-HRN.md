# ART-HRN Progress Note: `enemy_hornet` (Level 1 Neon + Level 2 Hard-Surface Pixel)

## What is done
- Added procedural Blender 4.5 build script `assets/level1/extras/build_b19.py` (imports `neon_style` and `extras_build` without editing existing scripts) and rendered `assets/level1/extras/enemy_hornet.png` (80x48, RGBA 8-bit, transparent background, facing `+X` like `enemy_lancer`).
- Added procedural Blender 4.5 build script `assets/level2/build_b19.py` (imports `assets/level2/build.py` and its `hardsurface_pixel` helper module without editing existing scripts) and rendered:
  - `assets/level2/enemy_hornet.png` (80x48, RGBA 8-bit, transparent background, facing `+X` like `enemy_lancer`)
  - `assets/level2/b19_contact.png` (960x420 side-by-side contact sheet comparing Level 1 neon synthwave and Level 2 hard-surface pixel hornets at 1x and 3x).
- Added stdlib-only acceptance tests in `tests/assets/test_b19_art.py` covering AC-001 (`sizes_and_format`) and AC-002 (`keys_resolve`).

## Render notes
- **Silhouette & orientation**: Wasp-like striker facing right (`+X`), matching `enemy_lancer`:
  - Forward needle stinger nose (`+X`) framed by mandible guard prongs and a glowing compound eye visor on the head.
  - Compact armored thorax connected via a pinched waist (petiole) to a tapered, segmented aft abdomen (`-X`).
  - Bold warning stripes across the abdomen (Level 1: glowing orange chevron bands over dark neon hull; Level 2: alternating `hot` gold / `accent` orange bands and `outline` dark armor ribs).
  - Swept-back upper and lower insectoid striker wings balanced vertically so the visible subject bounding box is centred.
- **Level 1 (`assets/level1/extras/build_b19.py`)**:
  - Engine: `BLENDER_EEVEE_NEXT`, 4 samples, orthographic side camera (`frame_w = 2.80`, exact 5:3 framing for 80x48), `FOG_GLOW` compositor glare, fixed `SEED = 1901`.
  - Output metrics: `80x48`, RGBA 8-bit, `clear = 0.629`, `solid = 0.110`, corners `(0, 0, 0, 0)`, subject bbox `(5, 4, 74, 43)`, center `(0.494, 0.490)`.
- **Level 2 (`assets/level2/build_b19.py`)**:
  - Engine: `BLENDER_EEVEE_NEXT`, 1 sample at `pixel_scale = 0.25` (20x12 upscaled 4x nearest-neighbor to 80x48), orthographic side camera with auto-bounds (`margin = 1.10`), fixed `SEED = 2901`.
  - Adjusted the forward stinger shaft/tip Z thickness (`0.42` / `0.40`) so the glowing tip reliably hits pixel centers at 20x12 resolution instead of subpixel-culling.
  - Output metrics: `80x48`, RGBA 8-bit, `clear = 0.692`, `solid = 0.308`, corners `(0, 0, 0, 0)`, subject bbox `(4, 8, 75, 39)`, center `(0.494, 0.490)`.
- **Contact sheet (`assets/level2/b19_contact.png`)**:
  - `960x420` RGBA 8-bit (`solid = 1.000`), two side-by-side dark review panels showing Level 1 (left) and Level 2 (right) at 3x (top) and 1x (bottom).

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_b19_art -v`:
  - **2/2 passed** in 0.204s (`test_sizes_and_format` / `sizes_and_format`, `test_keys_resolve` / `keys_resolve`).
- `timeout 900 tools/run_tests.sh`:
  - **411/412 passing, 1 pending/risky** (pre-existing pending test `tests/levels/test_mid_boss_stages.gd::test_stage_1_has_gatekeeper_mid_boss`, see `docs/progress/HOOK-3.md`), 112 scripts, 9874 asserts, 0 failures, exit code 0 (73.366s).
- Removed untracked Godot `*.import` files created during headless import so only the 7 assigned files appear in `git status`.

## What is left
- None for ART-HRN.

## Assumptions
- `enemy_hornet.png` is discovered automatically via `search_dirs` in `data/art/neon_synthwave.tres` (`res://assets/level1/extras`) and `data/art/hardsurface_pixel.tres` (`res://assets/level2`) without editing shared `.tres` or asset-list files.
