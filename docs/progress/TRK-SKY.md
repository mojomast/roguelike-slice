# TRK-SKY Progress

## Done

- Implemented procedural headless Blender build script `assets/level1/track/_build_sky/build.py`:
  - Inherits `STYLE = copy.deepcopy(neon_style.STYLE)` from `assets/level1/_shared/neon_style.py` and keeps all biome palettes, layout, and sheet settings data-driven at the top of the file.
  - Supports `LEVEL1_OUT` override for isolated test rendering.
  - Deterministic fixed seed (`STYLE["seed"] = 101`), procedural Blender 4.5 Eevee Next only (ortho camera, 2 TAA samples, `FOG_GLOW` glare, no network/addons/external textures).
  - Renders all 8 opaque, horizontally seamless 1920x1080 RGBA 8-bit sky LOOP tiles across the 4 level 1 biomes (neon city `s01-s02`, industrial `s03-s05`, data storm `s06-s07`, boss arena `s08`) with shared horizon height (`horizon_z = -0.85`), bullet-lane mean HSV value in `0.41-0.49` (< 70%), and neighbour brightness deltas <= `0.06` for smooth 384 px crossfades.
  - Renders `assets/level1/track/_build_sky/contact_sheet.png` (1884x788, 2x4 grid plus continuous 8-tile panoramic strip in track order).
- Documented render details, timing (~71 s total), and deviations in `assets/level1/track/_build_sky/NOTES.md`.
- Added acceptance test suite `tests/assets/test_level1_track_sky.py` (`test_sizes_and_format` and `test_edges_match`).

## Test results

- `timeout 1500 python3 -m unittest tests.assets.test_level1_track_sky -v`: **PASS** (2/2 tests passed in 86.7 s, including fresh headless Blender render via `LEVEL1_OUT`).
- `LEVEL1_SKIP_RENDER=1 timeout 300 python3 -m unittest tests.assets.test_level1_track_sky -v`: **PASS** (2/2 tests passed in 25.5 s against committed PNGs).
- `timeout 900 tools/run_tests.sh`: **PASS** (72 scripts, 296/296 tests passed, 3140 asserts, 61.2 s).

## What is left

- Nothing; all deliverables and acceptance criteria are complete.

## Assumptions

- `LEVEL1_OUT` mirrors the `assets/level1/track/` layout (`<LEVEL1_OUT>/<segment_id>/sky.png` and `<LEVEL1_OUT>/_build_sky/contact_sheet.png`).
- Godot `.import` files are not committed for the new track PNGs, per ticket instructions.
