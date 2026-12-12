# ART-L4BUL — Level 4 Cel Shock (Toon) Enemy Bullets

## What is done

Created the procedural Blender build script, rendered all five Cel Shock (toon) enemy bullet sprites and the contact sheet, and added the acceptance unittest suite:

- `assets/level4/build_bullets.py`: Headless Blender 4.5 script (`BLENDER_EEVEE_NEXT`, 8 samples, 4x supersample downsampled with premultiplied alpha, orthographic side view facing `+X`, transparent RGBA background, deterministic `SEED = 4407`). Imports shared cel-shading/scene helpers from `assets/level4/build_enemies_a.py` and PNG I/O/downsampling/blitting helpers from `assets/level3/build_enemies.py` without modifying either file.
- `assets/level4/bullet_enemy_round.png` (`18x18`, 8-bit RGBA): Glossy cartoon ink-indigo ball with hot-pink energy ring, blazing pure-white core, upper-left gloss highlight, and thick heavy black ink outline.
- `assets/level4/bullet_enemy_violet.png` (`16x16`, 8-bit RGBA): Plump directional violet paint drop facing `+X` with tapered trailing tail, bright lavender mid-glow, pale-white core, specular glint, and heavy black outline.
- `assets/level4/bullet_enemy_needle.png` (`28x9`, 8-bit RGBA): Sharpened yellow cartoon pencil-tip shard pointing right (`+X`) with pink eraser stub, silver ferrule, specular shaft stripe, pale wood cone, graphite tip, and heavy black outline.
- `assets/level4/bullet_enemy_big.png` (`34x34`, 8-bit RGBA): Slow wobbly orange-coral paint-splat orb with 7 irregular lobes, 3 peripheral paint droplets, heavy black inner ring, sunny-yellow ring, blazing white core, and heavy black outline.
- `assets/level4/bullet_enemy_curve.png` (`14x14`, 8-bit RGBA): Crisp 4-point cartoon star-shaped spark with warm-orange diagonal flares, blazing pure-white core, and heavy black outline.
- `assets/level4/bullets_contact.png` (`860x360`, 8-bit RGBA): Contact sheet displaying all five bullets at `3x` and `1x` composited directly over a real Level 4 background crop (`assets/level4/track/s01_ink_gate/` sky + far + mid + near layers).
- `tests/assets/test_level4_bullets.py`: Stdlib-only acceptance tests implementing `sizes_and_format` (AC-001) and `keys_resolve` (AC-002), checking exact pixel dimensions, 8-bit RGBA PNG format, transparent background/corners, non-empty subject, horizontal/vertical centering, and deterministic headless Blender rendering.

## Render notes

- Level 4 track backgrounds (`assets/level4/track/s01..s08/sky.png`) are saturated mid-dark purples, magentas, and blues. Every bullet uses a heavy black ink outline (`#0c0a16` solidify + 1px post-process `(10, 8, 18, 255)` border), flat stepped cel shading, and a blazing white/cream core (`max_luma = 255`) paired with contrasting warm yellows/oranges or luminous high-value highlights so bullets remain instantly readable against every sector background.
- Supersampling (`4x`) with premultiplied downsampling followed by 1px crisp ink outline stamping keeps the small `14x14` and `28x9` silhouettes clean and legible without fuzzy halos.
- `bullet_enemy_round` camera margin was tuned to `1.34` so its thick black ink border retains a clean transparent margin on all four edges.

## Test results

- `timeout 1500 python3 -m unittest tests.assets.test_level4_bullets -v`: **2/2 passed** in 26.85s (`test_sizes_and_format`, `test_keys_resolve`).
- `timeout 900 tools/run_tests.sh`: **216 scripts, 819 tests, 818 passing, 1 pending/risky** (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu` — `RenderingDevice is not available` headless), 19,647 asserts, exit code 0 (175.07s).

## What is left

- None. Art wiring into `data/art/` is out of scope (separate ticket).

## Assumptions

- `LEVEL4_OUT` environment variable redirects `build_bullets.py` output during test runs so tests do not mutate committed PNGs; `LEVEL4_SKIP_RENDER=1` allows fast verification against committed assets.
- Godot `.import` files generated during headless test runs are removed and not left in the working tree diff.
