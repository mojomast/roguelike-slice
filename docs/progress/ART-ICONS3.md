# ART-ICONS3 Progress Note

## Summary
Added four new 96x96 RGBA neon synthwave mutation card icons in `assets/level1/ui_cards_extra/` via a new procedural Blender script `assets/level1/ui_cards_extra/build_b23.py`, plus acceptance tests in `tests/assets/test_ui_cards_extra_b23.py`.

## Deliverables Completed
- `assets/level1/ui_cards_extra/build_b23.py` — procedural Blender 4.5 script importing shared helpers from `assets/level1/_shared/neon_style.py`, `assets/level1/_shared/level1_assets.py`, `assets/level1/ui_cards/build.py`, and `assets/level1/ui_cards_extra/build.py` (fixed seed `23042`, data-driven geometry/style parameters under `STYLE["ui_cards_extra_b23"]`).
- `assets/level1/ui_cards_extra/mut_side_winder.png` — 96x96 8-bit RGBA, transparent background (`clear=0.854`, `solid=0.051`, bbox center `(0.526, 0.495)`): cyan-rimmed player ship glyph facing right with a gold forward arrow and magenta straight-up and straight-down arrows with white cores.
- `assets/level1/ui_cards_extra/mut_heavy_rounds.png` — 96x96 8-bit RGBA, transparent background (`clear=0.588`, `solid=0.130`, bbox center `(0.484, 0.495)`): wide, blunt orange-rimmed slug bullet facing right with gold driving bands, white nose highlight, violet recoil bar, and cyan horizontal weight lines above and below.
- `assets/level1/ui_cards_extra/mut_thrill_seeker.png` — 96x96 8-bit RGBA, transparent background (`clear=0.840`, `solid=0.033`, bbox center `(0.500, 0.500)`): bold upward magenta/white heartbeat zigzag line with a violet echo trace, cyan baseline ticks, and a small gold/white 5-point star crowning the upper right.
- `assets/level1/ui_cards_extra/mut_combo_keeper.png` — 96x96 8-bit RGBA, transparent background (`clear=0.728`, `solid=0.104`, bbox center `(0.495, 0.505)`): gold and orange interlocking chain links with wrapping arcs around a small central cyan-bezel clock with crown nub, violet cardinal ticks, and white hands.
- `tests/assets/test_ui_cards_extra_b23.py` — stdlib unittest suite with `sizes_and_format` (AC-001) and `keys_resolve` (AC-002), re-rendering via headless Blender into a temp directory and verifying 96x96 8-bit RGBA, transparent background/corners, non-empty centered subject, and key resolution in `data/art/neon_synthwave.tres`.

## Render Notes
- Engine: `BLENDER_EEVEE_NEXT`, 4 TAA samples, ortho side camera (`world_width = 2.0`, `margin = 1.04`), transparent film, `FOG_GLOW` compositor glare (`threshold = 0.45`, `size = 6`, `mix = -0.18`), `Standard` view transform with `Medium High Contrast` look and `exposure = 0.25` (all inherited from `neon_style.py` and `ui_cards/build.py`).
- All four icons were designed with bold wire radii (`wire_radius = 0.055`, `detail_radius = 0.032`) and high-contrast inner white cores so silhouettes remain crisp when scaled down to 48 px.
- Deterministic output with fixed seed `23042`; no network, no external textures, no addons.

## Test Results
1. `timeout 1500 python3 -m unittest tests.assets.test_ui_cards_extra_b23 -v`:
   - **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 17.8s, exit code 0.
2. `timeout 900 tools/run_tests.sh`:
   - **124 scripts, 448 tests: 447 passed, 1 pre-existing pending** (`test_stage_1_has_splitter_and_lancer_waves` in `tests/levels/test_stage_1_b18_hookup.gd`), 10,687 asserts, 74.4s, exit code 0.

## Assumptions & Open Issues
- None. Only the seven assigned files are modified/added; generated Godot `.import` files were cleaned up and not left in the working tree.
