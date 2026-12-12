# ART-ICON-SB Progress Note

## Summary
Rendered the `mut_split_beam.png` (`96x96` RGBA 8-bit PNG) Level 1 neon card icon in `assets/level1/ui_cards_extra/` via a new procedural headless Blender script (`build_b29.py`) that imports the shared `neon_style` palette/render settings and existing `ui_cards` / `ui_cards_extra` build helpers without editing `build.py`, `build_b18.py`, `build_b20.py`, `build_b23.py`, existing icons, or shared asset tables.

## Deliverables
- `assets/level1/ui_cards_extra/build_b29.py`
- `assets/level1/ui_cards_extra/mut_split_beam.png` (compact cyan-rimmed right-facing emitter with hull fill, violet coil bars, and white muzzle core firing a bold magenta/white horizontal laser beam into a central gold-rimmed splitter prism diamond that forks into two symmetric angled magenta/white beams tipped with cyan flares)
- `tests/assets/test_ui_cards_extra_b29.py` (`sizes_and_format` / AC-001 and `keys_resolve` / AC-002)
- `docs/progress/ART-ICON-SB.md`

## Render Notes
- **Tooling**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level1/ui_cards_extra/build_b29.py`).
- **Render setup**: `BLENDER_EEVEE_NEXT`, 4 TAA samples, ortho side camera facing right (`world_width = 2.0`, `margin = 1.04`), transparent background (`film_transparent = True`), `FOG_GLOW` glare compositor node, 8-bit RGBA PNG output.
- **Style matching**: Imports `assets/level1/_shared/neon_style.py`, `assets/level1/_shared/level1_assets.py`, `assets/level1/ui_cards/build.py` (`icon_scene`, `plate`, `wire`, `closed`, `circle`, `star_polys`, `side_camera`), and `assets/level1/ui_cards_extra/build.py` (`_set_glare_param`). Uses the shared `wire_radius` (`0.055`) and `detail_radius` (`0.032`) with all geometry constants data-driven in `STYLE["ui_cards_extra_b29"]` so the silhouette matches `mut_*.png` and reads clearly when downscaled to `48x48` px.
- **Determinism**: Pure procedural geometry with fixed constants (`SEED = 29042`), no randomness, no external textures or addons.
- **Measured metrics**:
  - `mut_split_beam.png`: `96x96` RGBA 8-bit, clear `0.819`, solid `0.064`, bounding box `(6..91, 14..81)`, center `(0.505, 0.495)`, corners `(0, 0, 0, 0)`.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_ui_cards_extra_b29 -v`: **2/2 passed** (`test_keys_resolve`, `test_sizes_and_format`, 2.336s, including a full headless Blender render into a temporary directory).
- `timeout 900 tools/run_tests.sh`: **469/469 passing** (0 failures, 129 scripts, 11672 asserts, 63.584s, exit 0).

## Assumptions & Notes
- `assets/level1/ui_cards_extra/` is already searched recursively by `data/art/neon_synthwave.tres` (`res://assets/level1`), so `mut_split_beam.png` resolves without modifying `data/art/` or `_shared/level1_assets.py`.
- No contact sheet was generated because only `mut_split_beam.png`, `build_b29.py`, `test_ui_cards_extra_b29.py`, and `docs/progress/ART-ICON-SB.md` are in this ticket's file lease.
- Any untracked `*.import` files created by Godot's headless import pass are removed so only the four assigned files appear in `git status`.

## What Is Left
- None. All deliverables, acceptance tests, and the full GUT suite are green.
