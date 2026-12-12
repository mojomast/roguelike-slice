# ART-B23 Progress Note: enemy_scatterling

## What is done
- Created `assets/level1/extras/build_b23.py` importing helpers from `assets/level1/extras/build.py` and `assets/level1/_shared/neon_style.py` without modifying any existing scripts.
- Rendered `assets/level1/extras/enemy_scatterling.png` (56x48, 8-bit RGBA, transparent background, facing +X).
- Created `assets/level2/build_b23.py` importing helpers from `assets/level2/build.py` (and `assets/auditions/hardsurface_pixel/build.py`) without modifying any existing scripts.
- Rendered `assets/level2/enemy_scatterling.png` (56x48, 8-bit RGBA, transparent background, facing +X) and composited `assets/level2/b23_contact.png` (960x420, 8-bit RGBA) showing both styles side by side at 1x and 3x.
- Created `tests/assets/test_b23_art.py` verifying sizes, 8-bit RGBA format, transparent background, non-empty centered subject, build script helper imports, contact sheet dimensions, and `SkinDef` key resolution for both `neon_synthwave.tres` and `hardsurface_pixel.tres` (including `sizes_and_format` and `keys_resolve` entry points).

## Render notes
- **Subject**: `enemy_scatterling` — a small ribbed organic-mechanical seed-pod drone with eight glowing vents around its rim, facing right (`+X`) like `enemy_sniper`.
- **Level 1 (Neon Synthwave)**:
  - Rendered headless with `blender -b --factory-startup -noaudio -P assets/level1/extras/build_b23.py` (Blender 4.5.17 LTS, EEVEE Next, 4 samples, ortho side camera, frame `(2.10, 1.80)`, fixed `SEED = 2301`).
  - Design: dark translucent indigo ribbed ovoid hull with magenta rim wireframe, violet curved transverse ribs, cyan inner containment ring and rear calyx fins, forward magenta prow petals and orange/white directional optic visor (`+X`), and 8 radially arranged rim vents alternating orange and cyan with hot white cores.
  - Output checks: `56x48`, RGBA 8-bit, transparent corners `(0, 0, 0, 0)`, clear alpha ratio `0.435`, solid ratio `0.233`, subject bbox `(3, 3)-(53, 44)`, center `(0.500, 0.490)`.
- **Level 2 (Hard-Surface Pixel)**:
  - Rendered headless with `blender -b --factory-startup -noaudio -P assets/level2/build_b23.py` (Blender 4.5.17 LTS, EEVEE Next, 1 sample, 4x nearest pixel scale, ortho side camera, fixed `SEED = 2302`).
  - Design: armored gunmetal seed-pod hull with alternating steel/light armor ribs and dark recessed grooves, crimson enemy carapace plates, rear steel calyx fins (`-X`), forward enemy prow petals and cyan/hot optic visor (`+X`), central hot core hub, and 8 bold glowing rim vents (alternating `hot` and `enemy_hot`) sized to read clearly at `14x12` logical pixel resolution.
  - Output checks: `56x48`, RGBA 8-bit, transparent corners `(0, 0, 0, 0)`, clear alpha ratio `0.500`, solid ratio `0.500`, subject bbox `(4, 4)-(51, 43)`, center `(0.491, 0.490)`.
- **Contact sheet (`assets/level2/b23_contact.png`)**:
  - `960x420` RGBA 8-bit, comparing Level 1 neon (left panel, cyan header bar) and Level 2 hard-surface pixel (right panel, crimson header bar) at 3x (top) and 1x (bottom).

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_b23_art -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`), 0.282s, exit 0.
- `timeout 900 tools/run_tests.sh`: **124 scripts, 448 tests, 447 passing, 1 pre-existing pending** (`test_stage_1_has_splitter_and_lancer_waves`), **10,687 asserts, 0 failing**, 86.157s, exit 0.

## What is left
- Nothing for ART-B23. All 7 assigned deliverables are generated, verified, and uncommitted; untracked Godot `.import` files were cleaned up.

## Assumptions
- `enemy_scatterling.png` resolves via existing `search_dirs` in `data/art/neon_synthwave.tres` (`res://assets/level1/extras`) and `data/art/hardsurface_pixel.tres` (`res://assets/level2`) without editing shared asset lists or `.tres` files.
- `tests/assets/test_b23_art.py` exposes both unittest methods (`test_sizes_and_format`, `test_keys_resolve`) and top-level callable aliases (`sizes_and_format`, `keys_resolve`) to match AC-001 and AC-002.
