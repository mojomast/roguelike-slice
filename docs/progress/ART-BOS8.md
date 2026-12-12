# ART-BOS8 — Level 3 End-Boss: Heart of the Vein

## What is done
- Added procedural Blender 4.5 build script `assets/level3/build_boss.py` (deterministic `SEED = 3808`, headless `BLENDER_EEVEE_NEXT`, ortho side-view camera facing `+X` matching `enemy_sniper`, transparent background, imports helpers from `assets/level1/_shared/neon_style.py` and `assets/level1/extras/build.py` without editing shared files).
- Rendered all boss art deliverables:
  - `assets/level3/boss_heart_of_the_vein.png` (`352x320`, 8-bit RGBA, transparent background): Blood Flesh style — sculpted multi-chamber anatomical heart wrapped in pulsing hot-crimson and bile-amber coronary arteries, three distinct thick targetable artery stumps (superior aortic arch, anterior forward-facing `+X` stump, inferior ventral stump) with muscular collar rings and glowing target lumens, wet low-roughness clearcoat specular highlights, dark maroon myocardium, and a 3 px dark outline (`(0.032, 0.004, 0.008)`) composited behind the silhouette so it reads cleanly over Level 3 red backgrounds.
  - `assets/level1/extras/boss_heart_of_the_vein.png` (`352x320`, 8-bit RGBA, transparent background): Neon Synthwave copy built from the exact same 3D geometry and camera framing (silhouette IoU `0.9684` vs Blood Flesh), with dark indigo hull, magenta/crimson Fresnel neon rim glow, glowing neon arteries, hot orange/white target cores, and subtle 2 px magenta rim polish.
  - `assets/level3/boss_contact.png` (`1280x640`, 8-bit RGBA): Side-by-side contact sheet showing the Blood Flesh render over a deep blood-red gradient panel (left) and the Neon Synthwave render over a dark synthwave grid panel (right).
- Added stdlib-only acceptance test suite `tests/assets/test_level3_boss.py` with `test_sizes_and_format` (`sizes_and_format` AC-001) and `test_keys_resolve` (`keys_resolve` AC-002), verifying exact dimensions, 8-bit RGBA format, transparent background and corners, non-empty centred subject, shared silhouette consistency, contact sheet validity, and key resolution in both `data/art/blood_flesh.tres` (`res://assets/level3`) and `data/art/neon_synthwave.tres` (`res://assets/level1/extras`).

## Render notes
- Command: `blender -b --factory-startup -noaudio -P assets/level3/build_boss.py`
- Total render time: `7.68s` (8 Eevee samples for Blood Flesh, 4 Eevee samples for Neon Synthwave, low-quality fog glow).
- Camera: ortho side camera, frame `(5.50, 5.00)` world units (exact `1.10` aspect ratio for `352x320`), `margin = 1.04`, `distance = 18.0`.
- Measured sprite metrics:
  - `assets/level3/boss_heart_of_the_vein.png`: `352x320`, 8-bit RGBA, `clear=0.653`, `solid=0.343`, corners `(0, 0, 0, 0)`, subject bbox center `(0.501, 0.489)`.
  - `assets/level1/extras/boss_heart_of_the_vein.png`: `352x320`, 8-bit RGBA, `clear=0.663`, `solid=0.304`, corners `(0, 0, 0, 0)`, subject bbox center `(0.501, 0.489)`.
  - Blood vs Neon silhouette IoU: `0.9684`.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_boss -v`: **2/2 passed** (`0.708s`), including AC entry points `sizes_and_format` and `keys_resolve`.
- `timeout 900 tools/run_tests.sh`: **129 scripts, 469/469 tests passed, 11,672 asserts** (`97.666s`, exit code 0).

## What is left
- Nothing for ART-BOS8; all six deliverables are present and verified, with no `.import` files or out-of-lease files modified.

## Assumptions
- `data/art/blood_flesh.tres` already points `root_dir` to `res://assets/level3` and `data/art/neon_synthwave.tres` already lists `res://assets/level1/extras` in `search_dirs`, so placing `boss_heart_of_the_vein.png` in both directories resolves the key everywhere without editing any `.tres` files.
- No Godot `.import` files are included in the working tree diff per ticket rules.
