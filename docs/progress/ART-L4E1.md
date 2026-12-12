# ART-L4E1 Progress Note — Level 4 Toon Enemies Batch A

## What is done
- Added procedural Blender build script `assets/level4/build_enemies_a.py` (fixed `SEED = 4101`, imports PNG I/O, premultiplied supersample downsampling, and contact-sheet helpers from `assets/level3/build_enemies.py` plus sRGB/shading/camera helpers from `assets/auditions/toon_cel/build.py` without modifying any existing scripts).
- Rendered and saved all three flat-shaded TOON enemy sprites (8-bit RGBA, transparent background, 2x supersampled Eevee Next at 8 samples, 3-band constant cel shading, deterministic Ben-Day halftone shadow dots, and crisp 1px heavy black ink silhouette outlines) to `assets/level4/` and identical byte-for-byte copies to `assets/level1/extras/`:
  - `assets/level4/enemy_rubber_drone.png` & `assets/level1/extras/enemy_rubber_drone.png` (`48x44`)
  - `assets/level4/enemy_ink_blot.png` & `assets/level1/extras/enemy_ink_blot.png` (`48x44`)
  - `assets/level4/enemy_windup_toy.png` & `assets/level1/extras/enemy_windup_toy.png` (`48x44`)
- Rendered `assets/level4/enemies_a_contact.png` (`840x400`) showing all three enemies at `3x` over busy comic-halftone sky panels and `1x` over split dark-neon / comic-halftone swatches.
- Added acceptance test suite `tests/assets/test_level4_enemies_a.py` with `test_sizes_and_format` (`sizes_and_format` alias for AC-001) and `test_keys_resolve` (`keys_resolve` alias for AC-002).

## Render notes
- **Engine & pipeline**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level4/build_enemies_a.py`), `BLENDER_EEVEE_NEXT`, 8 TAA samples, 2x supersampling downsampled with premultiplied alpha, orthographic side-view camera from `-Y`, transparent film, `Standard` view transform.
- **Toon cel + ink + halftone look**: 3-band `CONSTANT` ColorRamp (`ShaderToRGB` -> `ValToRGB`) cel shading over saturated cartoon fills (hot pink `#ff2a8a`, sunny yellow `#ffe02e`, cyan `#16e2ff`, violet `#8c3dff`), inverted-hull `SOLIDIFY` interior ink rims (`#0c0a16`), deterministic 45-degree staggered Ben-Day halftone dots applied in the shaded luminance band before downsampling, and a crisp 1px heavy black ink silhouette outline (`RGBA (12, 10, 22, 255)`) for readability over busy toon backgrounds and dark neon space.
- **Orientation**: All three sprites are authored in side view facing `+X` (matching `enemy_sniper`, `enemy_leech`, and `SkinnedSprite` `flip_h = true` convention so left-flying enemies face left in gameplay).
- **enemy_rubber_drone (`48x44`)**: Bouncy hot-pink squash-and-stretch rubber sphere with a sunny-yellow equatorial bumper ring, glossy cartoon highlight pills, coiled top antenna bobble, violet/cyan spring coils + yellow suction-cup pogo pad underneath, big expressive goggle eye with angled brow, and twin cyan/yellow forward blasters (`+X`) signaling its aimed pair shot. Subject bbox `(6..42, 2..41)`, centre `(0.500, 0.489)`, `clear=0.580`, `solid=0.365`.
- **enemy_ink_blot (`48x44`)**: Bloopy cel-shaded violet/deep-violet ink-blot creature with glossy cyan/white wet-ink highlights, trailing/dangling ink drips, three detached orbiting ink droplets, mismatched googly eyes (white + sunny yellow), wide open hot-pink-rimmed mouth, and three poised glowing spit-globs (`+X`, yellow/pink/cyan) signaling its 3-bullet spread. Subject bbox `(2..45, 4..39)`, centre `(0.490, 0.489)`, `clear=0.505`, `solid=0.419`.
- **enemy_windup_toy (`48x44`)**: Chunky rounded cyan toy torso with sunny-yellow chest plate and hot-pink gem, hot-pink domed helmet with violet visor brim and yellow eye band, oversized sunny-yellow double-loop windup key on the rear (`-X`), forward-thrusting yellow/pink bumper arm (`+X`), and chunky hot-pink/violet marching boots in mid-stride. Subject bbox `(2..45, 3..40)`, centre `(0.490, 0.489)`, `clear=0.500`, `solid=0.397`.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level4_enemies_a -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 24.168s (includes fresh headless Blender render to a temporary directory and contract checks on both `assets/level4/` and `assets/level1/extras/`).
- `timeout 900 tools/run_tests.sh`: **702/702 passed** across **180 scripts** (**15879 asserts**, 332.989s).

## What is left
- Nothing for ART-L4E1. Level 4 art-set `.tres`, enemy `.tres` definitions, and wave hookups are separate tickets.

## Assumptions
- All three sprites follow the repository's `+X` side-view convention (`SkinnedSprite` applies `flip_h = true` for left-moving enemies) so they face left in gameplay.
- Untracked Godot `*.import` files generated during `tools/run_tests.sh` were cleaned up so only the assigned files remain in the working tree.
