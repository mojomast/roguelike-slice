# ART-ICON-RG Progress Note

## Summary
Rendered the `mut_rear_guard.png` (`96x96` RGBA 8-bit PNG) Level 1 neon card icon in `assets/level1/ui_cards_extra/` via a new procedural headless Blender script (`build_b20.py`) that imports the shared `neon_style` palette/render settings and existing `ui_cards` / `ui_cards_extra` build helpers without editing `build.py`, `build_b18.py`, existing icons, or shared asset tables.

## Deliverables
- `assets/level1/ui_cards_extra/build_b20.py`
- `assets/level1/ui_cards_extra/mut_rear_guard.png` (small cyan-rimmed right-facing ship glyph with hull fill and white cockpit core, subtle violet rear-guard arc behind the tail, one bold gold/white arrow-shot forward, and two bold orange/white angled arrow-shots firing back-up and back-down)
- `tests/assets/test_ui_cards_extra_b20.py` (`sizes_and_format` / AC-001 and `keys_resolve` / AC-002)
- `docs/progress/ART-ICON-RG.md`

## Render Notes
- **Tooling**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level1/ui_cards_extra/build_b20.py`).
- **Render setup**: `BLENDER_EEVEE_NEXT`, 4 TAA samples, ortho side camera facing right (`world_width = 2.0`, `margin = 1.04`), transparent background (`film_transparent = True`), `FOG_GLOW` glare compositor node, 8-bit RGBA PNG output.
- **Style matching**: Imports `assets/level1/_shared/neon_style.py`, `assets/level1/_shared/level1_assets.py`, `assets/level1/ui_cards/build.py` (`icon_scene`, `plate`, `wire`, `closed`, `circle`, `arrow_polys`, `side_camera`), and `assets/level1/ui_cards_extra/build.py` (`_set_glare_param`). Uses the shared `wire_radius` (`0.055`) and `detail_radius` (`0.032`) with all geometry constants data-driven in `STYLE["ui_cards_extra_b20"]` so the silhouette matches `mut_*.png` and reads clearly when downscaled to `48x48` px.
- **Determinism**: Pure procedural geometry with fixed constants (`SEED = 20042`), no randomness, no external textures or addons.
- **Measured metrics**:
  - `mut_rear_guard.png`: `96x96` RGBA 8-bit, clear `0.852`, solid `0.053`, bounding box `(10..86, 17..78)`, center `(0.500, 0.495)`, corners `(0, 0, 0, 0)`.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_ui_cards_extra_b20 -v`: **2/2 passed** (`test_keys_resolve`, `test_sizes_and_format`, 4.514s, including a full headless Blender render into a temporary directory).
- `timeout 900 tools/run_tests.sh`: **422/424 passing** (2 pre-existing pending tests in `tests/levels/test_mid_boss_stages.gd` and `tests/levels/test_stage_2_b18_hookup.gd`, 0 failures, 116 scripts, 10313 asserts, 67.75s, exit 0).

## Assumptions & Notes
- `assets/level1/ui_cards_extra/` is already searched recursively by `data/art/neon_synthwave.tres` (`res://assets/level1`), so `mut_rear_guard.png` resolves without modifying `data/art/` or `_shared/level1_assets.py`.
- No contact sheet was generated because only `mut_rear_guard.png`, `build_b20.py`, `test_ui_cards_extra_b20.py`, and `docs/progress/ART-ICON-RG.md` are in this ticket's file lease.
- Untracked `*.import` files created by Godot's headless import pass were cleaned up so only the four assigned files appear in `git status`.

## What Is Left
- None. All deliverables, acceptance tests, and the full GUT suite are green.
