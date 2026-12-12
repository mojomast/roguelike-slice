# ART-B16P Progress Note

## What Is Done

Created procedural hard-surface pixel art for three new Level 2 elements in `assets/level2/` via a new build script that imports `STYLE` and helpers from `assets/level2/build.py` without modifying it or any audition/art-set `.tres` files:

- `assets/level2/build_b16.py` — procedural Blender 4.5 build script (`SEED = 2016`, explicit deterministic geometry, no external textures/addons/network).
- `assets/level2/enemy_stalker.png` — `80x64` RGBA 8-bit PNG. Hunched forward-leaning gunmetal/steel hunter drone with a red arched dorsal carapace, tucked ventral strut/claw, a single prominent glowing targeting eye in an armored brow, under-slung twin parallel forward barrels with an amber charge strip, and a rear thruster, facing right (`+X`) to match `enemy_sniper`.
- `assets/level2/boss_overseer.png` — `320x320` RGBA 8-bit PNG. Floating eye-fortress with a large central glowing iris and vertical slit pupil, radial shutter teeth, an encircling ring of 8 segmented beveled gunmetal/red armor plates, forward prow emitter jaws, triple rear thrusters, and two armored side pods (dorsal `+Z` and ventral `-Z`) with energy conduits, glowing sensor eyes, and twin forward cannons, facing right (`+X`).
- `assets/level2/boss_overseer_core.png` — `64x64` RGBA 8-bit PNG. Glowing iris core matching `boss_overseer`'s central eye, framed by an armored octagonal bezel, four cardinal red armor clamps, four diagonal light-steel aperture blades, concentric glowing iris layers, and a vertical pupil slit.
- `assets/level2/b16_contact.png` — `1440x860` RGBA 8-bit contact sheet showing all three assets at 1x and zoomed nearest-neighbour scales (`boss_overseer` 1x/1.5x, `enemy_stalker` 1x/4x, `boss_overseer_core` 1x/4x).
- `tests/assets/test_b16_pixel_art.py` — unittest verifying exact pixel sizes, RGBA 8-bit non-interlaced format, transparent backgrounds/corners, non-empty centered subjects, contact sheet dimensions, build helper import, and `hardsurface_pixel.tres` `search_dirs` key resolution.

## Render Notes

- Command: `blender -b --factory-startup -noaudio -P assets/level2/build_b16.py`
- Blender version: 4.5.17 LTS
- Pipeline: `BLENDER_EEVEE_NEXT`, 1 sample, transparent film, orthographic side camera facing `+X`, `pixel_scale = 0.25` (4x nearest-neighbour pixel blocks), importing `STYLE`, materials, lighting, and mesh/render helpers from `assets/level2/build.py` (which delegates to `assets/auditions/hardsurface_pixel/build.py`) via `importlib.util.spec_from_file_location`.
- Wall-clock render time: `21.38s` total for all three sprites plus contact sheet.
- Measured sprite framing:
  - `enemy_stalker.png`: `80x64`, clear `0.613`, solid `0.388`, bbox `(4,8)-(75,55)`, center `(0.494, 0.492)`
  - `boss_overseer.png`: `320x320`, clear `0.649`, solid `0.351`, bbox `(32,16)-(287,303)`, center `(0.498, 0.498)`
  - `boss_overseer_core.png`: `64x64`, clear `0.453`, solid `0.547`, bbox `(4,4)-(59,59)`, center `(0.492, 0.492)`

## Test Results

- `timeout 1500 python3 -m unittest tests.assets.test_b16_pixel_art -v`: **2/2 passed** (`test_keys_resolve`, `test_sizes_and_format`) in `0.445s`.
- `timeout 900 tools/run_tests.sh`: **393/394 passed, 1 pre-existing pending** (`test_stage_1_has_gatekeeper_mid_boss`, see `docs/progress/HOOK-3.md`) across 106 scripts (9166 asserts) in `52.449s`, exit code `0`.

## What Is Left

None. All deliverables, unit tests, and full GUT suite checks are complete and passing.

## Assumptions

- `res://assets/level2` is already the first entry in `data/art/hardsurface_pixel.tres` `search_dirs`, so no `.tres` edits are required.
- All three sprites match `enemy_sniper`'s `+X` (right-facing) side-view orientation.
- Untracked Godot `*.png.import` files generated during headless test runs are removed before finishing so only assigned files appear in `git status`.
