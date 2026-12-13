# ART-L5BUL Progress Note: Level 5 Hive Forge Enemy Bullets

## What is done
- Created `assets/level5/build_bullets.py` to procedurally render all five Level 5 Hive Forge (biomech) enemy bullet sprites and their contact sheet via headless Blender (`blender -b --factory-startup -noaudio -P assets/level5/build_bullets.py`), importing shared geometry, lighting, PNG I/O, downsampling, and contact-sheet helpers from `assets/level3/build_enemies.py` and palette accents from `assets/level1/_shared/neon_style.py` without editing either file.
- Rendered all deliverables (8-bit RGBA PNG, straight alpha, transparent background, orthographic side view facing `+X`, fixed seed `SEED = 5307`, Eevee Next at 8 samples with 4x premultiplied supersampling and a crisp 1px dark outline ring `(5, 11, 10, 255)`):
  - `assets/level5/bullet_enemy_round.png` (`18x18`): glossy green-amber plasma orb with warm amber halo, hot pale core, upper-left specular glint, and dark socket/outline ring.
  - `assets/level5/bullet_enemy_violet.png` (`16x16`): smaller copper-orange spark with directional rear spark flares/tail, incandescent yellow-white core, and dark outline ring.
  - `assets/level5/bullet_enemy_needle.png` (`28x9`): chrome rivet-shard pointing right with a copper rivet head cap, dark chrome collar flange, faceted bright chrome shaft, and razor-bright central ridge/tip.
  - `assets/level5/bullet_enemy_big.png` (`34x34`): slow pulsing coolant-green orb with dark chrome containment bands, recessed core collar, bright pulsing coolant-green/mint-white nucleus, and four orbiting amber pressure studs.
  - `assets/level5/bullet_enemy_curve.png` (`14x14`): small steam-white droplet with subtle trailing tail, pure-white steam nucleus, and dark outline ring.
  - `assets/level5/bullets_contact.png` (`860x360`): displays all five bullets at `3x` and `1x` directly over a composited Level 5 background crop (`assets/level5/track/s05_hive_forge/` `sky.png` + `far.png` + `mid.png` + `near.png`).
- Created `tests/assets/test_level5_bullets.py` validating exact pixel dimensions, 8-bit RGBA format, transparent background and corners, non-empty centered subjects, contact sheet dimensions/fill, and key resolution under `assets/level5/`, with acceptance entry points `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).

## Render notes
- Engine: `BLENDER_EEVEE_NEXT`, 8 TAA samples, `4x` supersampling downsampled with premultiplied alpha, orthographic camera on `-Y` looking `+Y` (`Z` up).
- Readability: Every bullet combines a dark biomech socket rim + 1px post-process dark outline `(5, 11, 10, 255)` with an over-bright pale/white core (`emission` 4.6–5.6) and distinct hues (green-amber, copper-orange, chrome-silver, coolant-green, steam-white) so each projectile pops clearly against saturated Level 5 Hive Forge backgrounds.
- All palette colors, material parameters, camera framing margins, outline thresholds, and contact sheet layout settings are defined in top-level `STYLE`, `ASSETS`, and `SEED` constants.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level5_bullets -v`: **PASSED** (2/2 tests passed in 30.088s: `test_keys_resolve`, `test_sizes_and_format`, including fresh headless Blender render to a temporary directory via `LEVEL5_OUT`).
- `timeout 900 tools/run_tests.sh`: **PASSED** (216 scripts, 819 tests, 818 passing, 1 pending [`test_impulse_semantics_match_cpu` - RenderingDevice unavailable headless], 19647 asserts, 145.917s, exit code 0).

## What is left
- None for ART-L5BUL. Wiring Level 5 bullet keys into `data/art/` / `ASSET_CONTRACT.md` is handled by a separate ticket.

## Assumptions
- `assets/level5/track/s05_hive_forge/` is used as the representative Level 5 background crop for `bullets_contact.png` (with a dark biomech fallback if absent).
- Untracked Godot `.import` files and pre-existing foreign `.uid` files generated during the headless Godot import pass were cleaned up so only the ticket's assigned files appear in the working tree diff.
