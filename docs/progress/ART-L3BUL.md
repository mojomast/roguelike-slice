# ART-L3BUL Progress Note — Level 3 Blood-Level Enemy Bullets

## What is done
- Created `assets/level3/build_bullets.py` importing shared palette, geometry, lighting, PNG I/O, downsampling, and contact-sheet helpers from `assets/level3/build_enemies.py` (read-only).
- Rendered all five Level 3 blood-level enemy bullet sprites (exact `docs/ASSET_CONTRACT.md` sizes, 8-bit RGBA straight alpha, transparent background, side view facing +X):
  - `assets/level3/bullet_enemy_round.png` (18x18): glossy arterial blood droplet orb with a hot pale incandescent core, wet specular glint, and dark outline ring.
  - `assets/level3/bullet_enemy_violet.png` (16x16): smaller viscous bile-amber droplet with a lemon-white hot core and dark outline ring.
  - `assets/level3/bullet_enemy_needle.png` (28x9): faceted bone-white shard pointing right (+X) with notched barbs, dark marrow root, bright central ridge, and dark outline.
  - `assets/level3/bullet_enemy_big.png` (34x34): slow pulsing multi-lobed clot orb crisscrossed with dark surface veins, bile-amber pressure nodules, and an incandescent cream-orange pulsing core.
  - `assets/level3/bullet_enemy_curve.png` (14x14): compact pale magenta-white plasma droplet with a bright nucleus and dark outline ring.
- Rendered `assets/level3/bullets_contact.png` (860x360) showing all five bullets at 3x and 1x composited directly over a real Level 3 background crop (`assets/level3/track/s01_vein_gate/` sky + far + mid + near layers).
- Added `tests/assets/test_level3_bullets.py` (stdlib-only unittest with `sizes_and_format` and `keys_resolve` acceptance entry points).

## Render notes
- **Renderer:** Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/build_bullets.py`), `BLENDER_EEVEE_NEXT`, 8 samples, 4x supersample downsampled with premultiplied-alpha area averaging.
- **Determinism:** Fixed `SEED = 3307`, procedural Blender geometry and shader nodes only, no external textures, addons, or network.
- **Readability over red backgrounds:** Every bullet combines (1) a crisp 1px dark plum-black outline `(12, 2, 6, 255)` plus dark inner rim/vein framing, (2) hues separated from Level 3's dark crimson walls (hot pale cream, bile-amber gold, bleached bone-white, incandescent orange-cream, pale magenta-white), and (3) bright emissive cores reaching full luminance (`255`) so they read immediately at 1x over Level 3 backgrounds.
- **Margins & centering:** Per-sprite ortho camera margins (`1.18`–`1.44`) preserve at least 1px transparent padding on all edges and keep all corners strictly transparent (`alpha = 0`) with subjects well centered (`|cx - 0.5| <= 0.04`, `|cy - 0.5| <= 0.06`).

## Test results
1. `timeout 1500 python3 -m unittest tests.assets.test_level3_bullets -v`
   - **Result:** 2/2 passed (`test_sizes_and_format`, `test_keys_resolve`) in 23.252s (includes a fresh headless Blender render to a temporary directory).
2. `timeout 900 tools/run_tests.sh`
   - **Result:** 148 scripts, 551/551 tests passed, 13,224 assertions in 51.633s (`All tests passed!`).

## What is left
- None. All deliverables, acceptance tests, and full GUT suite checks are complete and green.

## Assumptions
- Sprite pixel dimensions follow the exact 1x logical sizes specified in the ticket and `docs/ASSET_CONTRACT.md` (`18x18`, `16x16`, `28x9`, `34x34`, `14x14`), matching existing Level 3 assets (`enemy_leech.png`, `enemy_clotter.png`, etc.).
- `data/art/blood_flesh.tres` resolves keys from `res://assets/level3` first before aliases/fallbacks, so placing the five `bullet_enemy_*.png` files in `assets/level3/` wires them up without editing any shared `.tres` files.
- Untracked Godot `*.import` files generated during `tools/run_tests.sh` were removed so only the nine assigned files appear in the working tree diff.
