# ART-L3E6 Progress Note — Level 3 Blood Enemies Batch b38

## What is done
- Added procedural Blender build script `assets/level3/build_enemies_b38.py` (fixed `SEED = 3838`, imports shared palette, geometry, lighting, PNG I/O, premultiplied supersample downsampling, 1px dark outline, and contact-sheet helpers from `assets/level3/build_enemies.py` without modifying existing scripts).
- Rendered and saved both blood-level enemy sprites (8-bit RGBA, transparent background, 2x supersampled Eevee Next at 8 samples, 1px dark silhouette outline) to `assets/level3/` and identical byte-for-byte copies to `assets/level1/extras/`:
  - `assets/level3/enemy_fibrin_weaver.png` & `assets/level1/extras/enemy_fibrin_weaver.png` (`52x44`)
  - `assets/level3/enemy_macrophage.png` & `assets/level1/extras/enemy_macrophage.png` (`72x64`)
- Rendered `assets/level3/enemies_b38_contact.png` (`720x380`) showing both enemies at `3x` over blood-red panels and `1x` over split dark/blood-red swatches.
- Added acceptance test suite `tests/assets/test_level3_enemies_b38.py` with `test_sizes_and_format` (`sizes_and_format` alias for AC-001) and `test_keys_resolve` (`keys_resolve` alias for AC-002).

## Render notes
- **Engine & pipeline**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b38.py`), `BLENDER_EEVEE_NEXT`, 8 TAA samples, 2x supersample downsampled with premultiplied alpha, orthographic side-view camera from `-Y`, transparent film, 1px dark outline (`RGBA (16, 3, 7, 255)`) matching `assets/level3/build_enemies.py`.
- **Orientation**: Both sprites are rendered in side view facing `+X` (matching `enemy_sniper`, `enemy_leech`, `enemy_clotter`, `enemy_plasma_cell`, and `enemy_bile_spitter`) because `SkinnedSprite` applies `flip_h = true` (`EnemyDef.flip = true`) for left-flying enemies so `enemy_fibrin_weaver` faces left in-game with its pale fibrin strands trailing behind it.
- **enemy_fibrin_weaver (`52x44`)**: Spidery coagulated clot cell with a wet crimson/glossy-crimson abdomen, dark vein straps, 6 arched chitinous jointed spider legs with glowing crimson knee knuckles and ivory claw tips, forward cephalothorax with clustered glowing bile-amber eyes and twin ivory fangs (`+X`), and a rear spinneret trailing 4 wavy pale cream-ivory fibrin strands linked by silk cross-bridges and caught crimson clot beads (`-X`). Subject bbox `(2..48, 5..38)`, centre `(0.481, 0.489)`, `clear=0.595`, `solid=0.245`.
- **enemy_macrophage (`72x64`)**: Large translucent amoeba-like white blood cell leaning pale pink-white so it stands out against crimson backgrounds. Built with a luminous pale pink-white cytoplasm backing, 8 organically wobbled amoeboid pseudopod lobes around the perimeter, a large dark multi-lobed kidney-bean nucleus, 9 vivid crimson engulfed red blood cell specks, and 3 small bile-amber lysosome vesicles, wrapped in a Fresnel-driven translucent outer membrane (`ShaderNodeLayerWeight` `Facing` -> `Alpha` `0.08..0.72` with `BLENDED` surface render method and backface culling). Initial uniform-alpha translucent shell washed out the interior organelles; switching to Fresnel rim-weighted alpha with backface culling kept the gelatinous pale pink-white silhouette while making the dark nucleus and engulfed red specks read cleanly at `72x64`. Subject bbox `(5..66, 6..58)`, centre `(0.493, 0.500)`, `clear=0.501`, `solid=0.271`.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b38 -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 19.426s (includes fresh headless Blender render to temp dir and contract checks on both `assets/level3/` and `assets/level1/extras/`).
- `timeout 900 tools/run_tests.sh`: **563/563 passed** across **152 scripts** (**13640 asserts**, 66.84s).

## What is left
- Nothing for ART-L3E6. Downstream enemy `.tres` definitions and wave hookups are separate tickets.

## Assumptions
- `enemy_fibrin_weaver` follows the repo's `+X` sprite convention (`src/skins/skinned_sprite.gd` / `EnemyDef.flip = true`) so it faces left in gameplay when flipped, trailing its fibrin strands behind it.
- Untracked Godot `*.import` files generated during `tools/run_tests.sh` were removed per the ticket rule ("Do not commit Godot .import files").
