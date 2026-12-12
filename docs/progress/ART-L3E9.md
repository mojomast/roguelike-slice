# ART-L3E9 Progress Note — Level 3 Blood Enemies Batch b44

## What is done
- Added procedural Blender build script `assets/level3/build_enemies_b44.py` (fixed `SEED = 4444`, imports shared palette, geometry, lighting, PNG I/O, premultiplied supersample downsampling, 1px dark outline, and contact-sheet helpers from `assets/level3/build_enemies.py` without modifying existing scripts).
- Rendered and saved both blood-level enemy sprites (8-bit RGBA, transparent background, 2x supersampled Eevee Next at 8 samples, 1px dark silhouette outline) to `assets/level3/` and identical byte-for-byte copies to `assets/level1/extras/`:
  - `assets/level3/enemy_eosinophil.png` & `assets/level1/extras/enemy_eosinophil.png` (`46x40`)
  - `assets/level3/enemy_basophil.png` & `assets/level1/extras/enemy_basophil.png` (`52x46`)
- Rendered `assets/level3/enemies_b44_contact.png` (`720x380`) showing both enemies at `3x` over blood-red panels and `1x` over split dark/blood-red swatches.
- Added acceptance test suite `tests/assets/test_level3_enemies_b44.py` with `test_sizes_and_format` (`sizes_and_format` alias for AC-001) and `test_keys_resolve` (`keys_resolve` alias for AC-002).

## Render notes
- **Engine & pipeline**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b44.py`), `BLENDER_EEVEE_NEXT`, 8 TAA samples, 2x supersample downsampled with premultiplied alpha, orthographic side-view camera from `-Y`, transparent film, 1px dark outline (`RGBA (16, 3, 7, 255)`) matching `assets/level3/build_enemies.py`.
- **Orientation**: Both sprites are authored in side view facing `+X` (matching `enemy_sniper`, `enemy_leech`, `enemy_clotter`, `enemy_plasma_cell`, and the `SkinnedSprite` `flip_h = true` convention so left-flying enemies face left in-game).
- **enemy_eosinophil (`46x40`)**: Bright coral-orange-pink round leukocyte (`eos_body` / `eos_lobe`, wet coat `1.0`, subsurface `0.28–0.30`) with a recessed deep-magenta bilobed nucleus (`eos_nucleus`), forward `+X` ruffled discharge rim, short trailing `-X` membrane cilia, subtle wet crimson surface veins (`vein`), and 14 glowing orange-gold/peach acidophilic granules (`eos_granule` / `eos_granule_hot`, emission `2.6` / `4.2`) set in dark sockets across the perimeter and face. Subject bbox `(2..43, 2..37)`, centre `(0.489, 0.487)`, `clear=0.421`, `solid=0.511`.
- **enemy_basophil (`52x46`)**: Bloated multi-lobed dark blue-violet leukocyte (`baso_body` / `baso_bulge`, wet coat `1.0`, subsurface `0.22–0.24`) with luminous violet stretched-membrane tension ridges (`baso_rim`), short trailing dark venous anchoring filaments on `-X`, and 11 oversized glossy dark indigo-black basophilic speckles (`baso_speckle`, coat `1.0`, roughness `0.06`) with subtle lighter violet stretched collars so every speckle reads clearly at `52x46`. Subject bbox `(2..49, 2..43)`, centre `(0.490, 0.489)`, `clear=0.371`, `solid=0.574`.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b44 -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 10.911s (includes fresh headless Blender render to temp dir and contract checks on both `assets/level3/` and `assets/level1/extras/`).
- `timeout 900 tools/run_tests.sh`: **693/693 passed** across **177 scripts** (**15749 asserts**, 141.998s).

## What is left
- Nothing for ART-L3E9. Downstream enemy `.tres` definitions and wave hookups are separate tickets.

## Assumptions
- `enemy_eosinophil` and `enemy_basophil` follow the repository's `+X` sprite convention (`SkinnedSprite` applies `flip_h = true` for left-flying enemies) so `enemy_eosinophil` faces left in gameplay when flipped.
- Untracked Godot `*.import` files and unrelated `.uid` files generated during `tools/run_tests.sh` were cleaned up so only the assigned files remain in the working tree.
