# ART-L4E5: Level 4 Toon/Cel Enemies Batch E

## What is done

Rendered three procedural Blender Level 4 TOON/cel enemy sprites (side view facing `+X` in Blender ortho camera so `SkinnedSprite` `flip_h` faces them left in-game, matching `enemy_sniper` and batches A–D), wrote each to `assets/level4/` and an identical copy to `assets/level1/extras/`, generated a 1x/3x contact sheet, and added the acceptance test module:

- `assets/level4/build_enemies_e.py` — procedural Blender 4.5 script importing shared PNG I/O, bounds, downsampling, and contact-sheet text/blitting helpers from `assets/level3/build_enemies.py` (read-only). Uses fixed `SEED = 4045`, Eevee Next (`BLENDER_EEVEE_NEXT`, 8 samples, 4x supersample), orthographic side camera, transparent background, 3-tone constant-ramp cel shading, Solidify backface-culled ink outlines, 45-degree Ben-Day halftone dots on shaded bands, and a crisp 1px post-downsample black ink contour.
- `assets/level4/enemy_glue_gunner.png` & `assets/level1/extras/enemy_glue_gunner.png` (`48x44`, RGBA 8-bit) — **Glue Gunner**: chunky cartoon school glue bottle with hot-pink/sunny-yellow comic label, violet stabilizer feet, cyan neck + sunny-yellow twist cap, orange-pop tapered applicator nozzle, expressive eyes/brow, and twin sticky cyan blobs oozing above and below the nozzle to telegraph the 2-way arc lob.
- `assets/level4/enemy_scribble_wisp.png` & `assets/level1/extras/enemy_scribble_wisp.png` (`48x44`, RGBA 8-bit) — **Scribble Wisp**: coiled hot-pink and violet 3D scribble-tube loops over a deep-violet core, trailing cyan/yellow zigzag lightning tail to telegraph fast zigzag motion, manic asymmetrical cartoon eyes, and a forward-pointing sunny-yellow/cyan aimed-shot dart.
- `assets/level4/enemy_origami_crane.png` & `assets/level1/extras/enemy_origami_crane.png` (`48x44`, RGBA 8-bit) — **Origami Crane**: faceted folded-paper crane built from crisp flat-shaded prisms with cyan/cream diamond body, swept-up hot-pink and sunny-yellow dorsal wings, angled cream neck, sunny-yellow folded head with hot-pink beak and cartoon eye, and swept violet origami tail.
- `assets/level4/enemies_e_contact.png` (`780x340`, RGBA 8-bit) — contact sheet displaying all three enemies at `3x` on a halftone comic panel and `1x` split across dark and busy hot-pink swatches.
- `tests/assets/test_level4_enemies_e.py` — stdlib-only `unittest` suite verifying `sizes_and_format` (AC-001) and `keys_resolve` (AC-002): exact `48x44` pixel dimensions, 8-bit RGBA, transparent background and corners, non-empty centered subject, byte-identical `level4` and `level1/extras` copies, contact sheet bounds, and skin resolution under `data/art/toon_cel.tres` and `data/art/neon_synthwave.tres`.

## Render notes

- Engine: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level4/build_enemies_e.py`), `BLENDER_EEVEE_NEXT`, 8 samples, 4x supersampling (`192x176` -> `48x44` premultiplied box downsample).
- Measured sprite metrics:
  - `enemy_glue_gunner.png`: `48x44` RGBA8, clear `0.57`, solid `0.38`, bbox `(2,9)-(45,35)`, center `(0.490, 0.500)`.
  - `enemy_scribble_wisp.png`: `48x44` RGBA8, clear `0.67`, solid `0.28`, bbox `(2,8)-(45,35)`, center `(0.490, 0.489)`.
  - `enemy_origami_crane.png`: `48x44` RGBA8, clear `0.77`, solid `0.19`, bbox `(3,9)-(44,34)`, center `(0.490, 0.489)`.
  - `enemies_e_contact.png`: `780x340` RGBA8.
- No external textures, addons, or network access; deterministic output with fixed `SEED = 4045`.

## Test results

- `timeout 1500 python3 -m unittest tests.assets.test_level4_enemies_e -v`: **2/2 passed** (`test_keys_resolve`, `test_sizes_and_format`) in `13.778s`.
- Direct AC alias check (`sizes_and_format()` and `keys_resolve()`): **passed**.
- `timeout 900 tools/run_tests.sh` (full Godot 4.8 GUT suite): **exit 0** — **214 scripts, 810 tests, 809 passing, 1 pending** (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`, RenderingDevice unavailable headless), **18875 asserts**, `187.025s`.

## What is left

- None. All deliverables, acceptance tests, and full GUT regression checks are complete and green.

## Assumptions

- Orientation follows the established Level 1–4 enemy art pipeline: rendered side view facing `+X` in Blender so `SkinnedSprite` flips enemies to face left in-game.
- Godot `.import` files and unrelated `.uid` files generated during headless `--import` were cleaned up so only the 10 assigned files remain in the working tree diff.
