# ART-L2: Level 2 hard-surface pixel enemies

## Done

- Created `assets/level2/build.py`, importing `STYLE`, palette, materials, lighting, camera, and procedural mesh/render helpers from `assets/auditions/hardsurface_pixel/build.py` via `sys.path` (without modifying any audition file).
- Rendered four deterministic procedural Blender 4.5 sprites (`BLENDER_EEVEE_NEXT`, 1 sample, transparent film, orthographic side camera facing `+X`, `pixel_scale = 0.25` for 4x nearest-neighbour pixel blocks) plus a review contact sheet:
  - `assets/level2/enemy_carrier.png` (128x64): bulky gunmetal/steel transport with red armor carapace, forward bridge eye, twin rear thrusters, and a recessed glowing hangar bay with gantry ribs and deck lights.
  - `assets/level2/enemy_mine.png` (64x64): spiked space mine with gunmetal/dark core, red bezel, glowing proximity eye, and 8 radial spikes.
  - `assets/level2/enemy_sniper.png` (96x48): compact angular gunmetal/red chassis with targeting optic and a long segmented rail-sniper barrel with cooling collars, warm orange charge slit, and hot muzzle tip.
  - `assets/level2/boss_gatekeeper.png` (384x256): gate-like mid-boss with rear bulkhead, upper and lower armored gate pods with twin forward cannons and capacitor nodes, and a central shuttered glowing core slit.
  - `assets/level2/contact_sheet.png` (1440x860): 1x and zoomed nearest-neighbour preview of all four sprites.
- Wrote `assets/level2/NOTES.md` documenting rendered assets, render time (~15.8 s warm / ~32.1 s cold), and minor framing note (`bpy.context.view_layer.update()` before auto-framing).
- Updated `data/art/hardsurface_pixel.tres` so `search_dirs` lists `res://assets/level2` first and `res://assets/auditions/hardsurface_pixel` second.
- Added `tests/assets/test_level2_enemies.py` with `test_sizes_and_format` (exact pixel dimensions, RGBA 8-bit, transparent background and corners, non-empty subject, centered subject bounding box, contact sheet, and support files) and `test_keys_resolve` (`hardsurface_pixel.tres` `search_dirs` order and resolution of all four keys to `res://assets/level2/<key>.png`).

## Test results

- `timeout 1500 python3 -m unittest tests.assets.test_level2_enemies -v`
  - 2 tests, 2 passed (`test_sizes_and_format`, `test_keys_resolve`), 0.632s.
- `timeout 900 tools/run_tests.sh`
  - 86 scripts, 335 tests, 335 passing, 4161 asserts (77.794s).
  - `tests/levels/test_level_2.gd`, `tests/skins/test_texture_filter.gd`, `tests/skins/test_asset_contract.gd`, and full simulation tests all stayed green.

## What is left

- Nothing for ART-L2. All deliverables and acceptance criteria are complete.

## Assumptions and notes

- Godot's import pass generated untracked `*.import` files (including under `assets/level2/` and `assets/level1/`); those were removed so the working tree contains only ART-L2's assigned files, as required by the ticket.
- `SkinDef.load_png()` reads unimported PNGs directly from disk when `.import` sidecars are absent, so Level 2 resolves `enemy_carrier`, `enemy_mine`, `enemy_sniper`, and `boss_gatekeeper` cleanly at runtime and in headless tests.
