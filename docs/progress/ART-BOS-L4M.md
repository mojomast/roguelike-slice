# Progress Note: ART-BOS-L4M — Level 4 Boss 'Windup Giant'

## Summary
Built the procedural Blender 4.5 asset pipeline and deliverables for the Level 4 toon boss **Windup Giant** (`boss_windup_giant`), along with its 1x/2x contact sheet and stdlib acceptance tests.

## What is done
- **Procedural build script**: `assets/level4/build_boss_l4m.py`
  - Imports shared palette and numpy/Blender image helpers from `assets/level1/_shared/neon_style.py` and `assets/level1/extras/build.py` without modifying existing scripts.
  - Uses Blender 4.5 headless (`blender -b --factory-startup -noaudio -P assets/level4/build_boss_l4m.py`), `BLENDER_EEVEE_NEXT` at 8 samples, orthographic side camera (`-Y` looking `+Y`, hull facing `+X`), transparent background, deterministic `SEED = 4041`, and data-driven `STYLE`/`ASSETS` dicts at top of file.
- **Boss sprites (280x250, 8-bit RGBA, straight alpha, facing +X)**:
  - `assets/level4/boss_windup_giant.png`
  - `assets/level1/extras/boss_windup_giant.png` (exact byte-identical copy so `boss_windup_giant` resolves in `neon_synthwave` as well as Level 4)
- **Contact sheet (1152x620, 8-bit RGBA)**:
  - `assets/level4/boss_l4m_contact.png` displaying `boss_windup_giant.png` at 1x (280x250) and 2x (560x500) on a violet toon backdrop with hot-pink/cyan/yellow trim bars.
- **Acceptance tests**: `tests/assets/test_level4_boss_l4m.py`
  - Implements `Level4BossL4mArt` with `test_sizes_and_format`, `test_keys_resolve`, and top-level AC aliases `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).

## Render notes
- **Visual design**: Chunky bouncy windup robot facing right (`+X`) with a hot-pink barrel torso, violet chest armor and expressive visor head with glowing cyan eye and sunny-yellow antenna orb, forward-reaching segmented cannon arm (`+X`) with flared cyan barrel and sunny-yellow muzzle ring, twin hover-boots with cartoon jet puffs, a giant sunny-yellow spinning windup key protruding from its back (`-X`) with large clear negative-space loop holes and cyan/white cartoon spin-swoosh arcs, and interlocking exposed clockwork gears (8-tooth sunny-yellow chest gear + 6-tooth cyan upper shoulder gear).
- **Toon cel shading & ink**: 3-band `CONSTANT` color ramp via Eevee `ShaderNodeShaderToRGB` driven by a white diffuse base (with `use_shadow = False` on lights so inverted-hull `SOLIDIFY` ink shells never self-shadow the inner mesh), producing saturated cel bands in hot pink (`#ff2e88`), sunny yellow (`#ffd92e`), electric cyan (`#00e5ff`), and violet (`#7c3aed`). Post-processing composites subtle 35-degree comic halftone dots into shadow regions and a crisp 4 px outer morphological ink outline (`#141022`).
- **Framing & metrics**:
  - Pixel size: `280x250`, RGBA 8-bit (`color_type=6`).
  - Alpha stats: `clear=0.611`, `solid=0.380`, all 4 corners transparent (`alpha=0`).
  - Subject bounding box: `x=11..264`, `y=14..224` (margins L=11, R=15, T=14, B=25 px), normalized center `(0.491, 0.476)`.
  - Headless render time: ~4.5 s on CPU.

## Test results
1. `timeout 1500 python3 -m unittest tests.assets.test_level4_boss_l4m -v`
   - **Ran 2 tests in 0.586s — OK** (`test_sizes_and_format`, `test_keys_resolve`).
   - Verified top-level AC aliases `sizes_and_format()` and `keys_resolve()` pass cleanly.
2. `timeout 900 tools/run_tests.sh`
   - **194 scripts, 745/745 tests passed, 16,799 asserts in 159.001s — All tests passed!**

## Assumptions & notes
- Level 4 does not yet have its own `data/art/*.tres` skin resource in the repo, so `test_keys_resolve` validates resolution through `data/art/neon_synthwave.tres` (`res://assets/level1/extras/boss_windup_giant.png`) and directly under `res://assets/level4/boss_windup_giant.png`.
- All Godot-generated untracked `.import` files and unrelated `.uid` files produced during the test import pass were removed so only the 6 assigned deliverables remain in the working tree.

## What is left
- None. All deliverables exist, both acceptance tests and the full GUT suite are green, and only the assigned files are changed.
