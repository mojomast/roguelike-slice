# ART-SWM Progress Note

## What Is Done
- Created `assets/level1/extras/build_b17.py` importing helpers from `assets/level1/extras/build.py` and `assets/level1/_shared/neon_style.py` (no existing build scripts modified) to render `assets/level1/extras/enemy_swarmling.png` (32x32, RGBA 8-bit, transparent background).
- Created `assets/level2/build_b17.py` importing helpers from `assets/level2/build.py` and its `hardsurface_pixel` module (no existing build scripts modified) to render `assets/level2/enemy_swarmling.png` (32x32, RGBA 8-bit, transparent background) and `assets/level2/b17_contact.png` (640x360 side-by-side contact sheet showing both styles at 1x and 4x).
- Created `tests/assets/test_b17_art.py` (stdlib-only unittest with `sizes_and_format` / AC-001 and `keys_resolve` / AC-002 entry points) validating every owned PNG's exact pixel size, 8-bit RGBA format, transparent background and corners, non-empty centered subject, build script helper imports, and `SkinDef` search-dir resolution.
- Ran both the Python asset acceptance suite and the full Godot GUT test suite; cleaned up untracked Godot `.import` sidecars generated during the headless import pass so only assigned files remain in the working tree.

## Render Notes
- **Tooling**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P <script>`), procedural geometry only, no external textures or addons, no network.
- **Facing & Silhouette**: Side view facing right (`+X`, matching `enemy_sniper`) with an orthographic camera. Designed as a tiny segmented insect-like dart drone (tapered abdomen with rear stinger thruster on `-X`, bulbous armored thorax, sharp pointed dart prow and bright forward optic eye on `+X`) with upper and lower swept buzzing wing streaks for clear readability at 32x32.
- **Level 1 (`neon_synthwave`)**:
  - Script: `assets/level1/extras/build_b17.py` (`SEED = 1017`, `BLENDER_EEVEE_NEXT`, 4 samples, `FOG_GLOW` glare tuned with `threshold = 0.65`, `size = 4`, `mix = -0.30` so small-scale details stay crisp).
  - Opaque dark-indigo hull backing (`body_alpha = 0.94`) with bold magenta neon rim, violet segmentation ribs, orange thorax core and stinger glow, bright cyan/white forward compound eye, and translucent cyan/violet buzzing wing fans with motion-blur streak wires.
  - Output metrics: `32x32`, RGBA 8-bit, `clear = 0.620`, `solid = 0.114`, corners `(0, 0, 0, 0)`, subject center `(0.484, 0.484)`.
- **Level 2 (`hardsurface_pixel`)**:
  - Script: `assets/level2/build_b17.py` (`SEED = 2017`, Workbench ortho render through `hardsurface_pixel` post-pipeline).
  - Uses `SWARMLING_PIXEL_SCALE = 0.5` (16x16 logical pixels upscaled 2x to 32x32, matching `pickup_medal` in `build_b14.py`) so the buzzing wing streaks, segmented gunmetal/steel/red carapace, light-steel dart nose, and glowing optic eye remain crisp at 32x32.
  - Output metrics: `32x32`, RGBA 8-bit, `clear = 0.684`, `solid = 0.316`, corners `(0, 0, 0, 0)`, subject center `(0.484, 0.484)`.
- **Contact Sheet (`assets/level2/b17_contact.png`)**:
  - `640x360`, RGBA 8-bit, composited via Blender's Python + NumPy with two dark review panels (Level 1 neon on the left with cyan top bar, Level 2 hard-surface pixel on the right with red top bar), each displaying `enemy_swarmling.png` at 4x (`128x128`, nearest-neighbor) above 1x (`32x32`).

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_b17_art -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 0.088s; alias entry points `sizes_and_format` and `keys_resolve` also verified directly.
- `timeout 900 tools/run_tests.sh`: **PASS** (exit 0) — **106 scripts, 394 tests, 393 passing, 1 pre-existing pending** (`test_stage_1_has_gatekeeper_mid_boss`, see `docs/progress/HOOK-3.md`), **9166 asserts** in 46.223s.

## What Is Left
- Nothing for ART-SWM. All deliverables are generated, tested, and uncommitted in the working tree.

## Assumptions
- `enemy_swarmling.png` resolves automatically through the existing `search_dirs` in `data/art/neon_synthwave.tres` (`res://assets/level1/extras`) and `data/art/hardsurface_pixel.tres` (`res://assets/level2`); no shared art manifests or key maps were edited per the ticket lease.
- Godot `.import` files generated during headless `tools/run_tests.sh` were removed before handoff per the rule not to commit `.import` files and to touch only assigned files.
