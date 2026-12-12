# ART-ICON-BN Progress Note

## Summary
Rendered the `mut_blood_needle.png` (`96x96` RGBA 8-bit PNG) Level 1 neon card icon in `assets/level1/ui_cards_extra/` via a new procedural headless Blender script (`build_b31.py`) that imports the shared `neon_style` palette/render settings and existing `ui_cards` / `ui_cards_extra` build helpers without editing existing build scripts, icons, or shared asset tables.

## Deliverables
- `assets/level1/ui_cards_extra/build_b31.py`
- `assets/level1/ui_cards_extra/mut_blood_needle.png` (tight right-facing fan of three thin crimson needles at `+16.5°`, `0°`, and `-16.5°` anchored by a compact magenta/crimson convergence arc on the left, with deep crimson body fills, crisp crimson neon rims, and glowing hot-white/crimson needle tips with 4-point glints)
- `tests/assets/test_ui_cards_extra_b31.py` (`sizes_and_format` / AC-001 and `keys_resolve` / AC-002)
- `docs/progress/ART-ICON-BN.md`

## Render Notes
- **Tooling**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level1/ui_cards_extra/build_b31.py`).
- **Render setup**: `BLENDER_EEVEE_NEXT`, 4 TAA samples, ortho side camera facing right (`world_width = 2.0`, `margin = 1.04`), transparent background (`film_transparent = True`), `FOG_GLOW` glare compositor node, 8-bit RGBA PNG output.
- **Style matching**: Imports `assets/level1/_shared/neon_style.py`, `assets/level1/_shared/level1_assets.py`, `assets/level1/ui_cards/build.py` (`icon_scene`, `plate`, `wire`, `closed`, `circle`, `star_polys`, `side_camera`), and `assets/level1/ui_cards_extra/build.py` (`_set_glare_param`). Extends `STYLE` locally with crimson palette keys and data-driven geometry constants in `STYLE["ui_cards_extra_b31"]` so the silhouette matches existing `mut_*.png` icons while preserving saturated crimson shafts and bright glowing tips.
- **Determinism**: Pure procedural geometry with fixed constants (`SEED = 31042`), no randomness, no external textures or addons.
- **Measured metrics**:
  - `mut_blood_needle.png`: `96x96` RGBA 8-bit, clear `0.842`, solid `0.057`, bounding box `(6..89, 22..73)`, center `(0.495, 0.495)`, corners `(0, 0, 0, 0)`.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_ui_cards_extra_b31 -v`: **2/2 passed** (`test_keys_resolve`, `test_sizes_and_format`, 2.466s, including a full headless Blender render into a temporary directory).
- `timeout 900 tools/run_tests.sh`: **485/485 passed** (134 scripts, 12049 asserts, 0 failures, 70.231s, exit 0).

## Assumptions & Notes
- `assets/level1/ui_cards_extra/` is already searched recursively by `data/art/neon_synthwave.tres` (`res://assets/level1`), so `mut_blood_needle.png` resolves without modifying `data/art/` or `_shared/level1_assets.py`.
- No contact sheet was generated because only `mut_blood_needle.png`, `build_b31.py`, `test_ui_cards_extra_b31.py`, and `docs/progress/ART-ICON-BN.md` are in this ticket's file lease.
- Untracked `*.import` files created by Godot's headless import pass were cleaned up so only the four assigned files appear in `git status`.

## What Is Left
- None. All deliverables, acceptance tests, and the full GUT suite are green.
