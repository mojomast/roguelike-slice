# ART-L3E8 Progress Note — Level 3 Blood Enemies Batch b43

## What is done
- Added procedural Blender build script `assets/level3/build_enemies_b43.py` (fixed `SEED = 4343`, imports shared palette, geometry, lighting, PNG I/O, premultiplied supersample downsampling, 1px dark outline, and contact-sheet helpers from `assets/level3/build_enemies.py` without modifying existing scripts).
- Rendered and saved both blood-level enemy sprites (8-bit RGBA, transparent background, 2x supersampled Eevee Next at 8 samples, 1px dark silhouette outline) to `assets/level3/` and identical byte-for-byte copies to `assets/level1/extras/`:
  - `assets/level3/enemy_neutrophil.png` & `assets/level1/extras/enemy_neutrophil.png` (`44x38`)
  - `assets/level3/enemy_thrombus.png` & `assets/level1/extras/enemy_thrombus.png` (`80x70`)
- Rendered `assets/level3/enemies_b43_contact.png` (`760x420`) showing both enemies at `3x` over blood-red panels and `1x` over split dark/blood-red swatches.
- Added acceptance test suite `tests/assets/test_level3_enemies_b43.py` with `test_sizes_and_format` (`sizes_and_format` alias for AC-001) and `test_keys_resolve` (`keys_resolve` alias for AC-002).

## Render notes
- **Engine & pipeline**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b43.py`), `BLENDER_EEVEE_NEXT`, 8 TAA samples, 2x supersample downsampled with premultiplied alpha, orthographic side-view camera from `-Y`, transparent film, 1px dark outline (`RGBA (16, 3, 7, 255)`) matching `assets/level3/build_enemies.py`.
- **Orientation**: Both sprites are rendered in side view facing `+X` (matching `enemy_sniper`, `enemy_leech`, `enemy_clotter`, `enemy_plasma_cell`, and `enemy_fibrin_weaver`) because `SkinnedSprite` applies `flip_h = true` (`EnemyDef.flip = true`) for left-flying enemies so `enemy_neutrophil` faces left in-game and `enemy_thrombus` trails its fibrin behind it.
- **enemy_neutrophil (`44x38`)**: Pale lilac-white multi-lobed white blood cell designed to stand out over crimson backgrounds while tying into the Level 3 organic look. Built with a luminous pale lilac cytoplasm backing, 8 organic perimeter lobes with forward-reaching `+X` probing pseudopods and a tapered rear lobe, a dark purple-black 3-lobed polymorphonuclear nucleus linked by chromatin bridges, 10 dark violet and crimson azurophilic granules clustered around the core, twin forward bile-amber chemotactic sensor vesicles, and a Fresnel-weighted lilac outer membrane rim (`ShaderNodeLayerWeight` `Facing` -> `Alpha` `0.0..0.58` with `BLENDED` render method and backface culling). Initial render's higher membrane coat/alpha slightly muted the dark nucleus; tuning the Fresnel ramp start to `0.40` with `0.0` center alpha kept the gelatinous lilac rim while giving crisp contrast to the dark granular core at `44x38`. Subject bbox `(2..40, 3..34)`, centre `(0.477, 0.487)`, `clear=0.484`, `solid=0.452`.
- **enemy_thrombus (`80x70`)**: Huge dark-red layered coagulated blood clot with a glossy cracked surface and trailing pale fibrin. Built from stacked dark-crimson/mahogany clot strata and 6 raised high-gloss dark-red fractured surface plates (`Coat Weight = 1.0`, `Roughness = 0.08`, `Coat Roughness = 0.03`) over a glowing crimson inner core, separated by jagged glowing crimson and hot bile-amber surface cracks, dark ridged vein-crust collars, trapped glossy clot nodules, and 9 cross-linked trailing pale-cream fibrin strands (`-X`) with clinging dark-red clot droplets. Compacted the trailing fibrin `-X` extent slightly on the second pass so the layered clot fills the `80x70` frame vertically with strong silhouette mass. Subject bbox `(4..75, 10..60)`, centre `(0.494, 0.500)`, `clear=0.529`, `solid=0.416`.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b43 -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 19.672s (includes fresh headless Blender render to temp dir and contract checks on both `assets/level3/` and `assets/level1/extras/`).
- `timeout 900 tools/run_tests.sh`: **687/687 passed** across **175 scripts** (**15634 asserts**, 59.206s).

## What is left
- Nothing for ART-L3E8. Downstream enemy `.tres` definitions and wave hookups are separate tickets.

## Assumptions
- `enemy_neutrophil` and `enemy_thrombus` follow the repo's `+X` sprite convention (`src/skins/skinned_sprite.gd` / `EnemyDef.flip = true`) so they face left in gameplay when flipped.
- Untracked Godot `*.import` files and out-of-lease `.uid` files generated during `tools/run_tests.sh` were removed so only the 8 assigned files appear in the working tree.
