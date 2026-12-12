# ART-L3E10 Progress Note

## Status
Done.

## What Was Done
- Created `assets/level3/build_enemies_b44b.py`, importing shared scene, lighting, geometry, PNG I/O, downsampling, dark outline, and contact-sheet helpers from `assets/level3/build_enemies.py` without modifying any existing scripts.
- Rendered two new blood-level enemy sprites procedurally in headless Blender 4.5 (`BLENDER_EEVEE_NEXT`, orthographic side view facing `+X`, transparent background, fixed seed `SEED = 4442`, 8 samples, 2x supersampling, dark outline pass):
  - `enemy_mast_cell.png` (`48x48`, RGBA 8-bit): round glossy purple cell packed with bright orchid/gold/hot-white histamine granules in dark membrane pockets, venous web, trailing `-X` frills, and a forward `+X` secretory pore with degranulation droplets.
  - `enemy_dendritic_cell.png` (`50x44`, RGBA 8-bit): spiny star-shaped pale cell with 8 long tapered dendritic arms, secondary forked twigs, glowing amber-crimson receptor tips, soma spines, fine dark crimson veins, and a recessed lobed crimson-violet nucleus.
- Wrote identical PNG copies to both `assets/level3/` and `assets/level1/extras/`.
- Generated `assets/level3/enemies_b44b_contact.png` (`720x380`, RGBA 8-bit) showing both sprites at 1x (over dark and blood-red swatches) and 3x.
- Added `tests/assets/test_level3_enemies_b44b.py` covering `sizes_and_format` (AC-001) and `keys_resolve` (AC-002), checking exact pixel dimensions, 8-bit RGBA format, transparent background and corners, non-empty centred subjects, byte-identical copies in `assets/level3/` and `assets/level1/extras/`, contact sheet validity, and key resolution under `data/art/blood_flesh.tres` and `data/art/neon_synthwave.tres`.

## Render Notes
- Engine: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b44b.py`), `BLENDER_EEVEE_NEXT`, 8 samples, 2x supersample downsampled with premultiplied alpha and dark outline.
- Measured sprite metrics:
  - `enemy_mast_cell.png`: 48x48 RGBA, clear=0.458, solid=0.479, bbox=(2,3)-(45,44), center=(0.490, 0.490).
  - `enemy_dendritic_cell.png`: 50x44 RGBA, clear=0.586, solid=0.259, bbox=(2,2)-(47,41), center=(0.490, 0.489).
  - `enemies_b44b_contact.png`: 720x380 RGBA, solid=1.000.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b44b -v`: **2/2 passed** (`test_keys_resolve`, `test_sizes_and_format`) in 8.155s (including full headless Blender re-render into a temporary directory).
- `timeout 900 tools/run_tests.sh`: **693/693 tests passed** across 177 scripts (15,749 asserts, 169.188s).

## What Is Left
None.

## Assumptions
- Both sprites are rendered in side view facing `+X` in the PNG, matching `assets/level1/extras/enemy_sniper.png` and all existing Level 3 blood enemies (`build_enemies.py`, `build_enemies_b30.py` through `build_enemies_b40.py`), so `SkinnedSprite` horizontal flip (`flip_h`) faces them left in-game.
- Untracked `.import` files and unrelated `.uid` files generated during Godot's import pass were cleaned up so only the 8 assigned deliverables are modified/untracked.
