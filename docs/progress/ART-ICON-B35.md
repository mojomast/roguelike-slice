# ART-ICON-B35 Progress Note

## Summary
Rendered three new `96x96` RGBA 8-bit Level 1 neon mutation card icons in `assets/level1/ui_cards_extra/` via a new procedural headless Blender script (`build_b35.py`) that imports the shared `neon_style` palette/render settings and existing `ui_cards` / `ui_cards_extra` build helpers without modifying existing build scripts, icons, or shared asset/data files.

## Deliverables
- `assets/level1/ui_cards_extra/build_b35.py`
- `assets/level1/ui_cards_extra/mut_clot_bomb.png` (heavy dark-red organic glob with inner clot nucleus, viscous droplets, magenta fuse collar, curved orange/gold fuse trail, and glowing multi-ray spark burst)
- `assets/level1/ui_cards_extra/mut_adrenaline.png` (right-facing cyan neon syringe angled upward-right with magenta fluid chamber, plunger/flange/ticks, glowing white needle tip glint, and a bold jagged gold/white lightning pulse surging across the barrel)
- `assets/level1/ui_cards_extra/mut_clotting_factor.png` (cyan neon shield perimeter tiled by six interlocking dark-red/crimson polygonal platelets with white fibrin cross-links and a glowing crimson keystone core)
- `tests/assets/test_ui_cards_extra_b35.py` (`sizes_and_format` / AC-001 and `keys_resolve` / AC-002)
- `docs/progress/ART-ICON-B35.md`

## Render Notes
- **Tooling**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level1/ui_cards_extra/build_b35.py`).
- **Render setup**: `BLENDER_EEVEE_NEXT`, 4 TAA samples, ortho side camera facing right (`world_width = 2.0`, `margin = 1.04`), transparent background (`film_transparent = True`), `FOG_GLOW` glare compositor node, 8-bit RGBA PNG output.
- **Style matching**: Imports `assets/level1/_shared/neon_style.py`, `assets/level1/_shared/level1_assets.py`, `assets/level1/ui_cards/build.py` (`icon_scene`, `plate`, `wire`, `closed`, `circle`, `rounded_rect`, `star_polys`, `side_camera`), and `assets/level1/ui_cards_extra/build.py` (`_set_glare_param`, `_rotate_pts`). Extends `STYLE` locally with dark-red/crimson palette keys and data-driven geometry constants in `STYLE["ui_cards_extra_b35"]`.
- **Determinism**: Pure procedural geometry with fixed constants (`SEED = 35042`), no randomness, no external textures or addons.
- **Measured metrics**:
  - `mut_clot_bomb.png`: `96x96` RGBA 8-bit, clear `0.713`, solid `0.216`, bounding box `(14..88, 9..77)`, center `(0.531, 0.448)`, corners `(0, 0, 0, 0)`.
  - `mut_adrenaline.png`: `96x96` RGBA 8-bit, clear `0.816`, solid `0.077`, bounding box `(13..87, 22..76)`, center `(0.521, 0.510)`, corners `(0, 0, 0, 0)`.
  - `mut_clotting_factor.png`: `96x96` RGBA 8-bit, clear `0.643`, solid `0.235`, bounding box `(17..78, 11..84)`, center `(0.495, 0.495)`, corners `(0, 0, 0, 0)`.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_ui_cards_extra_b35 -v`: **2/2 passed** (`test_keys_resolve`, `test_sizes_and_format`, 11.376s, including a full headless Blender render into a temporary directory).
- `timeout 900 tools/run_tests.sh`: **551/551 passed** (148 scripts, 13224 asserts, 0 failures, 65.544s, exit 0).

## Assumptions & Notes
- `assets/level1/ui_cards_extra/` is already searched recursively by `data/art/neon_synthwave.tres` (`res://assets/level1`), so all three new icons resolve without modifying `data/art/` or `_shared/level1_assets.py`.
- No contact sheet was generated because only the six assigned files are in this ticket's file lease.
- Untracked `*.import` files created by Godot's headless import pass were cleaned up so only the six assigned files appear in `git status`.

## What Is Left
- None. All deliverables, acceptance tests, and the full GUT suite are green.
