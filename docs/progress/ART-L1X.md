# ART-L1X Progress Note

## What is done
- Created procedural headless Blender build script `assets/level1/extras/build.py` importing `neon_style` and `level1_assets` from `assets/level1/_shared` without modifying any shared files.
- Rendered Level 1 neon synthwave extra sprites and contact sheet with Blender 4.5.17 LTS (`BLENDER_EEVEE_NEXT`, 4 samples, ortho side camera facing +X, transparent film, `FOG_GLOW` glare):
  - `assets/level1/extras/enemy_sniper.png` (96x48, RGBA 8-bit): dark indigo swept-wing sniper chassis, top targeting scope, magenta/cyan emissive trim, and long glowing accelerator barrel facing +X.
  - `assets/level1/extras/boss_gatekeeper.png` (384x256, RGBA 8-bit): gate-shaped mid-boss facing +X with two armored dark indigo gate pods (top/bottom), magenta/cyan glow edges, and a glowing central core slit; matched to `boss_mid.png` scale and shading with a distinct gate silhouette.
  - `assets/level1/extras/contact_sheet.png` (1600x900, RGBA 8-bit): scaled preview of both assets on the neon synthwave grid backdrop.
- Wrote `assets/level1/extras/NOTES.md` documenting assets, render timing (~33s cold / ~15s warm), and implementation notes.
- Updated `data/art/neon_synthwave.tres` so `search_dirs` includes `"res://assets/level1/extras"` after `"res://assets/level1"`.
- Added `tests/assets/test_level1_extras.py` checking build execution, exact pixel sizes, RGBA 8-bit format, transparent backgrounds and corners, non-empty centred subjects, contact sheet dimensions, and key resolution through `data/art/neon_synthwave.tres`.
- Removed untracked Godot `*.import` files created during the headless import pass so only assigned files are modified/added.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level1_extras -v`: **PASSED** (2/2 tests passed in 14.93s: `test_sizes_and_format`, `test_keys_resolve`).
- `timeout 900 tools/run_tests.sh`: **334/335 tests passed** (4161/4162 asserts, 86 scripts, 73.21s), **1 failing existing test**:
  - `tests/skins/test_asset_contract.gd::test_contract_documents_level_one_folders` (line 82) failed with:
    `contract names res://assets/level1/extras` — expects `` `res://assets/level1/extras` `` to appear verbatim in `docs/ASSET_CONTRACT.md`.

## What is left / Blocker
- **Existing test block**: Adding `"res://assets/level1/extras"` to `search_dirs` in `data/art/neon_synthwave.tres` (required by this ticket's spec) causes `tests/skins/test_asset_contract.gd::test_contract_documents_level_one_folders` to fail because `docs/ASSET_CONTRACT.md` only documents `` `res://assets/level1` `` and does not mention `` `res://assets/level1/extras` ``.
- Per hard rules, neither `docs/ASSET_CONTRACT.md` nor `tests/skins/test_asset_contract.gd` is in this ticket's assigned files, so both were left untouched.
- Follow-up needed: update `docs/ASSET_CONTRACT.md` to document `` `res://assets/level1/extras` `` (and the `enemy_sniper` / `boss_gatekeeper` keys if desired), after which `tools/run_tests.sh` will be 335/335 green.

## Assumptions
- `enemy_sniper.png` (96x48) and `boss_gatekeeper.png` (384x256) are single-frame static sprites (matching the spec sizes and `SkinDef` lookup rules for `<key>.png`).
- `assets/level1/_shared/level1_assets.py` was not edited (outside lease); `assets/level1/extras/build.py` imports `level1_assets` for `CONTACT_SHEET` and `filename()` and defines its local `ASSETS` table.
