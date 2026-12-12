# ART-ICONS Progress Note

## Summary
Rendered eight new Level 1 neon card icons (`96x96` RGBA 8-bit PNGs) and a `1600x900` contact sheet in `assets/level1/ui_cards_extra/` using a procedural headless Blender script that imports the shared `neon_style` palette/render settings and `assets/level1/ui_cards/build.py` geometry/compositing helpers without editing any existing asset files or shared tables.

## Deliverables
- `assets/level1/ui_cards_extra/build.py`
- `assets/level1/ui_cards_extra/mut_gamblers_bar.png` (dice with 5 pips + power-up capsule + spark)
- `assets/level1/ui_cards_extra/mut_hot_wire.png` (sparking lightning wire feeding a rightward cursor)
- `assets/level1/ui_cards_extra/mut_siege_mode.png` (heavy artillery cannon shell pointing right)
- `assets/level1/ui_cards_extra/mut_scatter_rounds.png` (shotgun muzzle + staggered 7-pellet fan)
- `assets/level1/ui_cards_extra/mut_seeker_drones.png` (twin seeker drones locking onto a magenta reticle)
- `assets/level1/ui_cards_extra/mut_spin_up.png` (6-barrel rotary gatling cluster with 3 speed arcs)
- `assets/level1/ui_cards_extra/mut_helix_coil.png` (intertwined cyan/magenta double helix with twin shot tips)
- `assets/level1/ui_cards_extra/mut_second_wind.png` (neon shield with regrowing refresh arc and heart emblem)
- `assets/level1/ui_cards_extra/contact_sheet.png` (4x2 grid of all eight icons on neon synthwave backdrop)
- `tests/assets/test_ui_cards_extra.py` (`sizes_and_format` and `keys_resolve`)

## Render Notes
- **Tooling**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level1/ui_cards_extra/build.py`).
- **Render setup**: `BLENDER_EEVEE_NEXT`, 4 TAA samples, ortho side camera (`world_width = 2.0`, `margin = 1.04`), transparent background (`film_transparent = True`), `FOG_GLOW` glare compositor node, 8-bit RGBA PNG output.
- **Style matching**: Imports `assets/level1/_shared/neon_style.py` and `assets/level1/ui_cards/build.py` helpers (`icon_scene`, `ui_materials`, `plate`, `wire`, `circle`, `rounded_rect`, `arrow_polys`, `star_polys`, `side_camera`, and numpy compositing helpers). Uses the same `wire_radius` (`0.055`) and `detail_radius` (`0.032`) so icons match `mut_crit.png` and read cleanly at `48x48` px.
- **Determinism**: Pure procedural geometry with fixed constants (`SEED = 42`), no randomness, no external textures or addons.
- **Measured metrics**: All 8 icons are `96x96` 8-bit RGBA, transparent corners `(0, 0, 0, 0)`, background clear ratio `0.67-0.83`, solid ratio `0.04-0.11`, bounding-box centers within `0.026` of `(0.500, 0.500)`. Total headless render time: ~40-64s.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_ui_cards_extra -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`, 39.254s, including full Blender render into temp dir).
- `timeout 900 tools/run_tests.sh`: **367/367 GUT tests passed** (97 scripts, 8189 asserts, 99.777s).

## Assumptions & Notes
- `data/upgrades/helix_coil.tres` and `data/upgrades/second_wind.tres` do not exist yet; their icons were styled directly from the ticket spec (`DNA double helix of two shots` and `shield with a regrowing arc/heart`) using the shared Level 1 neon palette.
- `assets/level1/ui_cards_extra/` sits inside `res://assets/level1`, which `data/art/neon_synthwave.tres` already searches recursively; no changes to `data/art/` or `level1_assets.py` were needed.
- Untracked `*.png.import` files generated during Godot's headless import pass were cleaned up so only the assigned files appear in `git status`.

## What Is Left
- None. All deliverables, acceptance tests, and the full GUT suite are green.
