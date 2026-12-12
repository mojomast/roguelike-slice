# ART-B22 Progress Note

## Status
Done. All deliverables for `boss_hive_mother` and `enemy_orbiter` in both Level 1 (neon synthwave) and Level 2 (hard-surface pixel) styles, the combined `b22_contact.png` contact sheet, and `tests/assets/test_b22_art.py` are complete and verified.

## Deliverables
- `assets/level1/extras/build_b22.py` — procedural Blender 4.5 script importing helpers from `assets/level1/extras/build.py` and `assets/level1/_shared/neon_style.py` (without modifying either).
- `assets/level1/extras/boss_hive_mother.png` — 288x224 RGBA 8-bit neon synthwave sprite, facing +X.
- `assets/level1/extras/enemy_orbiter.png` — 64x64 RGBA 8-bit neon synthwave sprite, symmetric.
- `assets/level2/build_b22.py` — procedural Blender 4.5 script importing helpers from `assets/level2/build.py` and `assets/auditions/hardsurface_pixel/build.py` (without modifying either), plus compositing `b22_contact.png`.
- `assets/level2/boss_hive_mother.png` — 288x224 RGBA 8-bit hard-surface pixel sprite, facing +X.
- `assets/level2/enemy_orbiter.png` — 64x64 RGBA 8-bit hard-surface pixel sprite, symmetric.
- `assets/level2/b22_contact.png` — 1440x860 RGBA 8-bit contact sheet displaying all four B22 sprites side-by-side (Level 1 neon left, Level 2 pixel right) at zoomed and 1x native scales.
- `tests/assets/test_b22_art.py` — stdlib unittest suite validating sizes, RGBA 8-bit format, transparent backgrounds, non-empty centered subjects, helper imports, contact sheet bounds, and skin key resolution (`sizes_and_format` and `keys_resolve` entry points).

## Render Notes
- **Engine & Camera**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P <script>`), `BLENDER_EEVEE_NEXT`, orthographic side-view camera looking along `+Y` onto the `XZ` plane, transparent background (`film_transparent = True`), fixed seeds (`SEED = 2201` for Level 1, `SEED = 2202` for Level 2), no addons, no external textures.
- **Level 1 Neon (`assets/level1/extras/build_b22.py`)**:
  - Uses `neon_style.STYLE` palette and `FOG_GLOW` compositor pass (`4` samples), extending local palette entries for the glowing egg sacs (`sac_shell`, `sac_glow`, `egg_hot`).
  - `boss_hive_mother` (288x224, frame `5.40 x 4.20`): bloated segmented insectoid abdomen/thorax with 7 arched cyan carapace ribs, upper/lower flank cradles holding two glowing orange/amber egg sacs with internal hot egg clusters and magenta chitin straps, central brood reactor core, rear `-X` ovipositor vent, and forward `+X` armored head with compound eyes, antennae, and twin mandibles. Render metrics: `clear=0.587`, `solid=0.310`, `corners=(0,0,0,0)`, bbox fill `88% x 81%`, center `(0.502, 0.498)`.
  - `enemy_orbiter` (64x64, frame `2.30 x 2.30`): compact octagonal hull with four symmetric cardinal emitter arms, glowing orange/white emitter tips, diagonal violet stabilizer struts, and a concentric violet/magenta/cyan/orange/white glowing central hub. Render metrics: `clear=0.699`, `solid=0.125`, `corners=(0,0,0,0)`, bbox fill `88% x 88%`, center `(0.492, 0.492)`.
  - Render time: `28.06s` total.
- **Level 2 Hard-Surface Pixel (`assets/level2/build_b22.py`)**:
  - Uses `hardsurface_pixel` materials, lighting, bevels, and `pixel_scale = 0.25` (4x nearest-neighbor upscale: `72x56 -> 288x224` for `boss_hive_mother`, `16x16 -> 64x64` for `enemy_orbiter`, `1` sample).
  - `boss_hive_mother` (288x224): gunmetal/red-chitin bloated insectoid hull, 6 heavy steel/light-trimmed carapace ribs with dorsal/ventral spikes, two glowing flank egg sacs (`enemy_hot` + `accent` + `hot` egg nodes) clasped by dark chitin straps, rear `-X` ovipositor thruster, and forward `+X` armored head with compound eyes and pincer mandibles. Render metrics: `clear=0.576`, `solid=0.424`, `corners=(0,0,0,0)`, bbox fill `90% x 86%`, center `(0.491, 0.498)`.
  - `enemy_orbiter` (64x64): octagonal gunmetal/steel hub with four symmetric cardinal red-armored emitter arms, bright collars, glowing emitter tips, diagonal braces, and a layered `enemy_hot`/`accent`/`hot` central hub. Render metrics: `clear=0.734`, `solid=0.266`, `corners=(0,0,0,0)`, bbox fill `88% x 88%`, center `(0.492, 0.492)`.
  - `b22_contact.png` (1440x860): composites all four sprites (Level 1 neon on the left panel, Level 2 pixel on the right panel) showing `boss_hive_mother` at `1.5x` and `1x` and `enemy_orbiter` at `3x` and `1x`.
  - Render time: `21.29s` total.

## Test Results
1. `timeout 1500 python3 -m unittest tests.assets.test_b22_art -v`
   - **Result**: PASS (`Ran 2 tests in 1.401s`, `OK`)
   - Verified both `sizes_and_format` (AC-001) and `keys_resolve` (AC-002) unittest methods and module-level alias functions.
2. `timeout 900 tools/run_tests.sh`
   - **Result**: PASS (exit code `0`)
   - **Counts**: `118` scripts, `430` tests, `427` passing, `3` risky/pending (pre-existing `HOOK-3`, `HOOK-5A`, `HOOK-5B`), `10378` asserts, `111.587s`.

## What Is Left
Nothing. All acceptance criteria are satisfied and only the assigned files are modified/added (untracked `.import` files generated during the Godot test run were cleaned).

## Assumptions
- `boss_hive_mother` and `enemy_orbiter` resolve directly by filename via `search_dirs` in `data/art/neon_synthwave.tres` (`res://assets/level1/extras`) and `data/art/hardsurface_pixel.tres` (`res://assets/level2`), matching `build_b16.py` and `build_b18.py` without editing shared `.tres` files.
- `enemy_orbiter` uses 4-fold cardinal symmetry (`0, 90, 180, 270` deg) for crisp pixel-grid alignment at 64x64 (`16x16` upscaled 4x in Level 2) while guaranteeing transparent corners.
