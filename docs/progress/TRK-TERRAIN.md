# TRK-TERRAIN Progress

## Done
- Created `assets/level1/track/_build_terrain/build.py`:
  - Uses `STYLE = copy.deepcopy(neon_style.STYLE)` from `assets/level1/_shared/neon_style.py` and parses `data/levels/tracks/level_1_track.tres` directly for segment terrain polylines (`s03`–`s06`) and set-piece sizes.
  - Renders `s03_foundry_intake`, `s04_foundry_stacks`, `s05_coolant_trench`, and `s06_storm_front` as one continuous procedural Blender (`BLENDER_EEVEE_NEXT`, 2 samples, fixed seed `20261211`) 12480×1080 strip (4 seamless tiles with 96 px bleed) and slices into four 3264×1080 opaque RGBA 8-bit PNGs with 192 art px pixel-identical overlaps.
  - Paints rock geometry 24 art px past the collision polylines with lit edge detail sitting directly on the polygon edges and a smooth biome transition from burnt iron + furnace orange (`s03`–`s05`, with cyan-teal coolant conduits in `s05`) to wet slate + data green (`s06`).
  - Renders all six transparent set-piece sprites at 1.5× `SetPieceDef.size`:
    - `assets/level1/track/s01_neon_gate/billboard.png` (360×144)
    - `assets/level1/track/s02_neon_boulevard/holo_tower.png` (180×300)
    - `assets/level1/track/s04_foundry_stacks/vent_turret.png` (144×60, housing only)
    - `assets/level1/track/s04_foundry_stacks/stack_light.png` (120×90)
    - `assets/level1/track/s05_coolant_trench/coolant_valve.png` (225×72)
    - `assets/level1/track/s06_storm_front/storm_pylon.png` (135×225)
  - Supports `LEVEL1_OUT` environment variable override and writes `assets/level1/track/_build_terrain/contact_sheet.png` (1920×1080).
- Created `assets/level1/track/_build_terrain/NOTES.md`.
- Created `tests/assets/test_level1_track_terrain.py` checking `test_sizes_and_format` (exact pixel dimensions, 8-bit RGBA, opaque terrain, transparent set pieces & corners, contact sheet & build files) and `test_edges_match` (192 art px pixel-identical overlap across `s03`→`s04`→`s05`→`s06`).

## Test results
- `blender -b --factory-startup -noaudio -P assets/level1/track/_build_terrain/build.py`: exit 0 (57s).
- `timeout 1500 python3 -m unittest tests.assets.test_level1_track_terrain -v`: 2/2 passed (`test_sizes_and_format` OK, `test_edges_match` OK).
- `timeout 900 tools/run_tests.sh`: 72 scripts, 296/296 tests passed, 3140 asserts, 67.02s, exit 0.

## What is left
- Nothing. All deliverables are present, verified, and uncommitted; untracked Godot `.import` files generated during testing were cleaned so `git status` contains only the 15 assigned files.

## Assumptions
- Per ticket rules ("Do not commit Godot .import files"), untracked `.import` files created when running `tools/run_tests.sh` were removed after the GUT run.
