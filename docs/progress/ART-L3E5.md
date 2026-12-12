# ART-L3E5 Progress Note — Level 3 Blood Enemies Batch b35

## What is done
- Added procedural Blender build script `assets/level3/build_enemies_b35.py` (fixed `SEED = 3535`, imports shared palette, geometry, lighting, PNG I/O, premultiplied supersample downsampling, 1px dark outline, and contact-sheet helpers from `assets/level3/build_enemies.py` without modifying existing scripts).
- Rendered and saved both blood-level enemy sprites (8-bit RGBA, transparent background, 2x supersampled Eevee Next at 8 samples, 1px dark silhouette outline) to `assets/level3/` and identical byte-for-byte copies to `assets/level1/extras/`:
  - `assets/level3/enemy_sickle_cell.png` & `assets/level1/extras/enemy_sickle_cell.png` (`48x40`)
  - `assets/level3/enemy_parasite.png` & `assets/level1/extras/enemy_parasite.png` (`24x20`)
- Rendered `assets/level3/enemies_b35_contact.png` (`720x380`) showing both enemies at `3x` over blood-red panels and `1x` over split dark/blood-red swatches.
- Added acceptance test suite `tests/assets/test_level3_enemies_b35.py` with `test_sizes_and_format` (`sizes_and_format` alias for AC-001) and `test_keys_resolve` (`keys_resolve` alias for AC-002).

## Render notes
- **Engine & pipeline**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b35.py`), `BLENDER_EEVEE_NEXT`, 8 TAA samples, 2x supersample downsampled with premultiplied alpha, orthographic side-view camera from `-Y`, transparent film, 1px dark outline (`RGBA (16, 3, 7, 255)`) matching `assets/level3/build_enemies.py`.
- **Orientation**: Both sprites are authored in side view facing `+X` (matching `enemy_sniper`, `enemy_leech`, `enemy_clotter`, `enemy_bile_spitter`, and `SkinnedSprite` `flip_h = true` convention so left-flying enemies face left in-game).
- **enemy_sickle_cell (`48x40`)**: Deep-red crescent-shaped cell (`sickle_body`, wet coat `1.0`) built from a tapered curved Bezier arc with sharp upper/lower sickle horn tips, a continuous glossy bright-crimson outer rim (`sickle_rim`) along the leading arc, a recessed dark venous core (`sickle_core`) framed by a deep-flesh socket and a subtle bile-amber organelle spark, plus branching dark veins. Initial render had the rim highlight slightly recessed mid-arc and the dark core subtle; nudged `SICKLE_RIM_POINTS` outward and enlarged `sickle_dark_core` so both the glossy rim and dark core read cleanly at `48x40`. Subject bbox `(7..40, 1..38)`, centre `(0.490, 0.487)`, `clear=0.61`, `solid=0.33`.
- **enemy_parasite (`24x20`)**: Tiny pale wriggling parasite (`parasite_pale` / `parasite_ridge`, wet coat `1.0`, subsurface `0.28`) built from a sinuous S-curved tapered spine with segmented body rings, a fine dark dorsal vein, a whip tail tip at `-X`, a crimson sucker collar, a prominent curved ivory-chitin hooked head + dorsal barb at `+X`, and a bright bile-amber eye-spot for readability at `24x20`. Subject bbox `(1..22, 3..16)`, centre `(0.479, 0.475)`, `clear=0.63`, `solid=0.25`.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b35 -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 8.937s (includes fresh headless Blender render to temp dir and contract checks on both `assets/level3/` and `assets/level1/extras/`).
- `timeout 900 tools/run_tests.sh`: **551/551 passed** across **148 scripts** (**13224 asserts**, 68.294s).

## What is left
- Nothing for ART-L3E5. Downstream enemy `.tres` definitions and wave hookups are separate tickets.

## Assumptions
- `enemy_sickle_cell` and `enemy_parasite` follow the repository's `+X` sprite convention (`SkinnedSprite` applies `flip_h = true` for left-flying enemies) so the sickle cell faces left in gameplay when flipped.
- Untracked Godot `*.import` files generated during `tools/run_tests.sh` were cleaned up per the ticket rule ("Do not commit Godot .import files").
