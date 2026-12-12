# ART-L3E7 Progress Note — Level 3 Blood Enemies Batch b40

## What is done
- Added procedural Blender build script `assets/level3/build_enemies_b40.py` (fixed `SEED = 4040`, imports shared palette, geometry, lighting, PNG I/O, premultiplied supersample downsampling, 1px dark outline, and contact-sheet helpers from `assets/level3/build_enemies.py` without modifying existing scripts).
- Rendered and saved both blood-level enemy sprites (8-bit RGBA, transparent background, 2x supersampled Eevee Next at 8 samples, 1px dark silhouette outline) to `assets/level3/` and identical byte-for-byte copies to `assets/level1/extras/`:
  - `assets/level3/enemy_lymph_node.png` & `assets/level1/extras/enemy_lymph_node.png` (`56x52`)
  - `assets/level3/enemy_prion.png` & `assets/level1/extras/enemy_prion.png` (`26x22`)
- Rendered `assets/level3/enemies_b40_contact.png` (`720x380`) showing both enemies at `3x` over blood-red panels and `1x` over split dark/blood-red swatches.
- Added acceptance test suite `tests/assets/test_level3_enemies_b40.py` with `test_sizes_and_format` (`sizes_and_format` alias for AC-001) and `test_keys_resolve` (`keys_resolve` alias for AC-002).

## Render notes
- **Engine & pipeline**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b40.py`), `BLENDER_EEVEE_NEXT`, 8 TAA samples, 2x supersample downsampled with premultiplied alpha, orthographic side-view camera from `-Y`, transparent film, 1px dark outline (`RGBA (16, 3, 7, 255)`) matching `assets/level3/build_enemies.py`.
- **Orientation**: Both sprites are authored in side view facing `+X` (matching `enemy_sniper`, `enemy_leech`, `enemy_clotter`, `enemy_sickle_cell`, and `SkinnedSprite` `flip_h = true` convention so left-flying enemies face left in-game).
- **enemy_lymph_node (`56x52`)**: Swollen glossy multi-lobed bile-green-amber node (`lymph_body` / `lymph_lobe`, wet coat `1.0`, subsurface `0.26–0.28`) with short crimson-flesh afferent/efferent lymphatic vessel stubs, thick branching dark veins (`vein`) hugging the front surface, four satellite bile-amber germinal follicles, and a recessed dark-collared pulsing germinal core (`lymph_core_outer` + `lymph_core_hot`, emission `2.8` / `4.8`). Subject bbox `(3..52, 3..48)`, centre `(0.491, 0.490)`, `clear=0.418`, `solid=0.534`.
- **enemy_prion (`26x22`)**: Small twisted crimson-violet folded protein shard (`prion_body`, `prion_fold`, `prion_ridge`, wet coat `1.0`, metallic `0.12–0.18`) built from two counter-twisted interlocking tapered Bezier beta-strands, five flat-shaded faceted shard spikes forming a crisp leading `+X` tip and angular upper/lower/rear folds, a bright glossy crimson-violet crease ridge, a dark venous shadow seam, and a hot catalytic glint (`prion_spark`) for readability at `26x22`. Subject bbox `(1..24, 3..18)`, centre `(0.481, 0.477)`, `clear=0.582`, `solid=0.281`.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b40 -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 8.778s (includes fresh headless Blender render to temp dir and contract checks on both `assets/level3/` and `assets/level1/extras/`).
- `timeout 900 tools/run_tests.sh`: **660/660 passed** across **166 scripts** (**15204 asserts**, 83.501s).

## What is left
- Nothing for ART-L3E7. Downstream enemy `.tres` definitions and wave hookups are separate tickets.

## Assumptions
- `enemy_lymph_node` and `enemy_prion` follow the repository's `+X` sprite convention (`SkinnedSprite` applies `flip_h = true` for left-flying enemies) so `enemy_prion` faces left in gameplay when flipped.
- Untracked Godot `*.import` files and unrelated `.uid` files generated during `tools/run_tests.sh` were cleaned up so only the assigned files remain in the working tree.
