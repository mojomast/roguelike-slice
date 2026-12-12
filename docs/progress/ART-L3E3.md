# ART-L3E3 Progress Note — Level 3 Blood Enemies Batch b31

## What is done
- Added procedural Blender build script `assets/level3/build_enemies_b31.py` (fixed `SEED = 3131`, imports shared palette, geometry, lighting, PNG I/O, premultiplied supersample downsampling, 1px dark outline, and contact-sheet helpers from `assets/level3/build_enemies.py` without modifying existing scripts).
- Rendered and saved both blood-level enemy sprites (8-bit RGBA, transparent background, 2x supersampled Eevee Next at 8 samples, 1px dark silhouette outline) to `assets/level3/` and identical byte-for-byte copies to `assets/level1/extras/`:
  - `assets/level3/enemy_bile_spitter.png` & `assets/level1/extras/enemy_bile_spitter.png` (`56x48`)
  - `assets/level3/enemy_platelet_mine.png` & `assets/level1/extras/enemy_platelet_mine.png` (`40x40`)
- Rendered `assets/level3/enemies_b31_contact.png` (`720x380`) showing both enemies at `3x` over blood-red panels and `1x` over split dark/blood-red swatches.
- Added acceptance test suite `tests/assets/test_level3_enemies_b31.py` with `test_sizes_and_format` (`sizes_and_format` alias for AC-001) and `test_keys_resolve` (`keys_resolve` alias for AC-002).

## Render notes
- **Engine & pipeline**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b31.py`), `BLENDER_EEVEE_NEXT`, 8 TAA samples, 2x supersample downsampled with premultiplied alpha, orthographic side-view camera from `-Y`, transparent film, 1px dark outline (`RGBA (16, 3, 7, 255)`) matching `assets/level3/build_enemies.py`.
- **Orientation**: Both sprites are rendered in side view facing `+X` (matching `enemy_sniper`, `enemy_leech`, `enemy_clotter`, and `enemy_vein_crawler`) because `SkinnedSprite` applies `flip_h = true` for left-flying enemies so the puckered mouth faces left in-game.
- **enemy_bile_spitter (`56x48`)**: Swollen translucent amber-tinted bile sac (`bile_membrane`, alpha `0.56`, transmission `0.35`, wet coat `1.0`) wrapping a glowing amber reservoir (`bile_glow` / `bile_hot` core + internal bubbles) with a dark fleshy backing, wet crimson dorsal/ventral crests, branching dark veins, trailing cilia at `-X`, and a puckered 7-fold sphincter mouth at `+X` with a poised bright amber bile droplet. Subject bbox `(3..52, 5..42)`, centre `(0.491, 0.490)`, `clear=0.53`, `solid=0.39`.
- **enemy_platelet_mine (`40x40`)**: Compact spiky pale-pink platelet cluster (6 organic lobes in `platelet_wet`/`platelet_rose`, 8 primary radial spikes + 4 angled depth barbs with dark crimson collars and vein tethers) framing a recessed dark vein socket and a saturated pulsing crimson-red core (`core_pulse` emission `1.65` + `core_hot` highlight) plus 3 small bile-amber warning nodules. Initial render blew the red core toward white at emission `3.4`/`4.8`; tuned down to `1.65`/`2.2` with saturated crimson RGB so the pulsing red core reads clearly against the pale-pink lobes. Subject bbox `(2..37, 2..36)`, centre `(0.487, 0.475)`, `clear=0.59`, `solid=0.33`.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b31 -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 14.16s (includes fresh headless Blender render to temp dir and contract checks on both `assets/level3/` and `assets/level1/extras/`).
- `timeout 900 tools/run_tests.sh`: **485/485 passed** across **134 scripts** (**12049 asserts**, 68.845s).

## What is left
- Nothing for ART-L3E3. Downstream enemy `.tres` definitions and wave hookups are separate tickets.

## Assumptions
- `enemy_bile_spitter` follows the repo's `+X` sprite convention ("Face like enemy_sniper" / `SkinnedSprite` `flip_h`) so its puckered mouth faces left in gameplay when flipped.
- Untracked Godot `*.import` files generated during `tools/run_tests.sh` were removed per the ticket rule ("Do not commit Godot .import files").
