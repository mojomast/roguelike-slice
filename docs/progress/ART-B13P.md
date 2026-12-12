# ART-B13P Progress Note

## What Is Done

Created procedural hard-surface pixel art for three new Level 2 enemies/bosses in `assets/level2/` via a new build script that imports `STYLE` and helpers from `assets/level2/build.py` without modifying it or any audition/art-set `.tres` files:

- `assets/level2/build_b13.py` — procedural Blender 4.5 build script (`SEED = 2013`, explicit deterministic geometry, no external textures/addons/network).
- `assets/level2/enemy_lancer.png` — `96x48` RGBA 8-bit PNG. Slim lance-nosed gunmetal/steel interceptor with swept-back red delta wings, glowing cockpit visor, forward plasma lance tip, and rear thruster, facing right (`+X`) to match `enemy_sniper`.
- `assets/level2/enemy_bomber.png` — `128x64` RGBA 8-bit PNG. Wide-bellied armored bomber with red dorsal carapace, aft tail fin, glowing cockpit visor, recessed ventral bomb bay with angled red bay doors and three visible glowing bombs, and twin rear thrusters, facing right (`+X`).
- `assets/level2/boss_dreadnought.png` — `512x256` RGBA 8-bit PNG. Long capital battleship with multi-tiered gunmetal/red armor hull, forward bow cannon battery, three distinct dorsal turret bumps (aft, superfiring mid, fore) with twin cannons and beacons, a large recessed mid-hull glowing reactor core with containment clamps and energy conduits, ventral gun blister, and triple rear thrusters, facing right (`+X`).
- `assets/level2/b13_contact.png` — `1440x860` RGBA 8-bit contact sheet showing all three assets at 1x and zoomed nearest-neighbour scales (boss 1x/1.5x, bomber 1x/3x, lancer 1x/4x).
- `tests/assets/test_b13_pixel_art.py` — unittest verifying exact pixel sizes, RGBA 8-bit non-interlaced format, transparent backgrounds/corners, non-empty centered subjects, contact sheet dimensions, build helper import, and `hardsurface_pixel.tres` `search_dirs` key resolution.

## Render Notes

- Command: `blender -b --factory-startup -noaudio -P assets/level2/build_b13.py`
- Blender version: 4.5.17 LTS
- Pipeline: `BLENDER_EEVEE_NEXT`, 1 sample, transparent film, orthographic side camera facing `+X`, `pixel_scale = 0.25` (4x nearest-neighbour pixel blocks), importing `STYLE`, materials, lighting, and mesh/render helpers from `assets/level2/build.py` (which delegates to `assets/auditions/hardsurface_pixel/build.py`) via `importlib.util.spec_from_file_location` to avoid shadowing the `build` module name.
- Wall-clock render time: ~34.7s (cold shader compile) / ~12.3s (warm shader cache).
- Measured sprite framing:
  - `enemy_lancer.png`: `96x48`, clear `0.688`, solid `0.312`, bbox `(4,8)-(87,39)`, center `(0.474, 0.490)`
  - `enemy_bomber.png`: `128x64`, clear `0.434`, solid `0.566`, bbox `(4,8)-(123,55)`, center `(0.496, 0.492)`
  - `boss_dreadnought.png`: `512x256`, clear `0.504`, solid `0.496`, bbox `(24,32)-(487,223)`, center `(0.499, 0.498)`

## Test Results

- `timeout 1500 python3 -m unittest tests.assets.test_b13_pixel_art -v`: **2/2 passed** (`test_keys_resolve`, `test_sizes_and_format`) in 0.914s.
- `timeout 900 tools/run_tests.sh`: **361/361 passed** across 95 scripts (8105 asserts) in 135.788s.

## What Is Left

None. All deliverables, unit tests, and full GUT suite checks are complete and passing.

## Assumptions

- `res://assets/level2` is already the first entry in `data/art/hardsurface_pixel.tres` `search_dirs`, so no `.tres` edits are required.
- All three sprites match `enemy_sniper`'s `+X` (right-facing) side-view orientation.
- Untracked Godot `*.png.import` files generated during headless test runs are removed before finishing so only assigned files appear in `git status`.
