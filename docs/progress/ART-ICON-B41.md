# ART-ICON-B41 Progress Note

## Summary
Rendered three new `96x96` RGBA 8-bit Level 1 neon mutation card icons in `assets/level1/ui_cards_extra/` via a new procedural headless Blender script (`build_b41.py`) that imports the shared `neon_style` palette/render settings and existing `ui_cards` / `ui_cards_extra` build helpers without modifying any existing scripts, icons, or shared asset/data files.

## Deliverables
- `assets/level1/ui_cards_extra/build_b41.py`
- `assets/level1/ui_cards_extra/mut_platelet_plating.png` (directional cyan-framed armour plate layered with nine overlapping crimson-rimmed scale/armour platelets, bright white leading-edge bevel glints, and gold corner rivets)
- `assets/level1/ui_cards_extra/mut_hemostasis.png` (crimson organic clot with glowing core and white fibrin stitches sealing an open magenta-rimmed wound cleft, framed by a glowing emerald/cyan check ring with a crisp white/emerald checkmark seal badge)
- `assets/level1/ui_cards_extra/mut_marrow_driver.png` (heavy bone-white slug facing right with a crimson marrow drive band, four helical cyan/white drilling spiral flutes with recessed shadows, bright drill spearhead nose, gold torque spin arcs, and violet recoil bar)
- `tests/assets/test_ui_cards_extra_b41.py` (`sizes_and_format` / AC-001 and `keys_resolve` / AC-002)
- `docs/progress/ART-ICON-B41.md`

## Render Notes
- **Tooling**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level1/ui_cards_extra/build_b41.py`).
- **Render setup**: `BLENDER_EEVEE_NEXT`, 4 TAA samples, ortho side camera facing right (`world_width = 2.0`, `margin = 1.04`), transparent background (`film_transparent = True`), `FOG_GLOW` glare compositor node, 8-bit RGBA PNG output.
- **Style matching**: Imports `assets/level1/_shared/neon_style.py`, `assets/level1/_shared/level1_assets.py`, `assets/level1/ui_cards/build.py` (`icon_scene`, `plate`, `wire`, `closed`, `circle`, `arrow_polys`, `side_camera`), and `assets/level1/ui_cards_extra/build.py` (`_set_glare_param`). Extends `STYLE` locally with crimson, bone-white, and emerald palette keys plus data-driven geometry constants in `STYLE["ui_cards_extra_b41"]`.
- **Determinism**: Pure procedural geometry with fixed constants (`SEED = 41042`), no randomness, no external textures or addons.
- **Measured metrics**:
  - `mut_platelet_plating.png`: `96x96` RGBA 8-bit, clear `0.546`, solid `0.313`, bounding box `(14..84, 17..78)`, center `(0.510, 0.495)`, corners `(0, 0, 0, 0)`.
  - `mut_hemostasis.png`: `96x96` RGBA 8-bit, clear `0.539`, solid `0.176`, bounding box `(12..83, 12..83)`, center `(0.495, 0.495)`, corners `(0, 0, 0, 0)`.
  - `mut_marrow_driver.png`: `96x96` RGBA 8-bit, clear `0.665`, solid `0.256`, bounding box `(6..85, 13..82)`, center `(0.474, 0.495)`, corners `(0, 0, 0, 0)`.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_ui_cards_extra_b41 -v`: **2/2 passed** (`test_keys_resolve`, `test_sizes_and_format`, 9.710s, including a full headless Blender render into a temporary directory).
- `timeout 900 tools/run_tests.sh`: **660/660 passed** (166 scripts, 15204 asserts, 0 failures, 55.688s, exit 0).

## Assumptions & Notes
- `assets/level1/ui_cards_extra/` is already searched recursively by `data/art/neon_synthwave.tres` (`res://assets/level1`), so all three new icons resolve without modifying `data/art/` or `_shared/level1_assets.py`.
- No contact sheet was generated because only the six assigned files are in this ticket's file lease.
- Untracked `*.import` files and two unrelated `.uid` files generated during Godot's headless import pass were cleaned up so only the six assigned files appear in `git status`.

## What Is Left
- None. All deliverables, acceptance tests, and the full GUT suite are green.
