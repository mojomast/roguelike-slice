# ART-L3E2 Progress Note

## What is done
- Added procedural Blender generator `assets/level3/build_enemies_b30.py` (imports organic mesh, scene, and PNG helpers from `assets/auditions/biomech/build.py` without modifying any existing scripts or shared asset lists).
- Rendered both blood-level enemy sprites and wrote identical RGBA 8-bit PNGs to both `assets/level3/` and `assets/level1/extras/` so keys resolve under both `blood_flesh` (`root_dir = "res://assets/level3"`) and `neon_synthwave` (`search_dirs` includes `"res://assets/level1/extras"`):
  - `enemy_marrow_turret.png` (64x56): calcified bony mound turret with ribbed carapace, wet crimson/sinew tendril base, rear bony counter-spurs, dorsal bile-amber marrow cyst, and marrow-filled organic bone barrel facing right (`+X`, matching `enemy_sniper`).
  - `enemy_plasma_cell.png` (32x32): glossy biconcave red blood cell (parametric Evans-Fung erythrocyte mesh) with a bright Fresnel crimson rim, recessed central dimple, and subtle leading bile-amber plasma glint facing right (`+X`).
- Generated `assets/level3/enemies_b30_contact.png` (720x360) displaying both sprites at 1x and 3x on framed dark-crimson panels.
- Added acceptance test suite `tests/assets/test_level3_enemies_b30.py` implementing `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).

## Render notes
- **Renderer**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b30.py`), `BLENDER_EEVEE_NEXT`, 8 samples, transparent film, orthographic side camera facing `+X`.
- **Palette & shading**: Wet crimson (`(0.76, 0.035, 0.065)`), bright crimson rim (`(0.98, 0.24, 0.28)`), deep venous shadow (`(0.24, 0.010, 0.026)`), calcified bone (`(0.86, 0.77, 0.58)`), and emissive bile-amber marrow (`(0.96, 0.74, 0.16)`), aligned with `data/vfx/tints/blood_flesh.tres` and `tests/levels/test_level_3.gd`. Three-point wet-specular lighting (`KeySun`, `FillSun`, `RimSun`, plus `WetGlint` point light) with coat roughness 0.05–0.08.
- **Supersampling & dark outlines**: Rendered at 2x target resolution (`128x112` and `64x64`), area-downsampled in premultiplied alpha via `numpy` to exact pixel dimensions, and finished with a crisp 1px dark crimson-black silhouette outline (`rgba(20, 4, 9, 255)`).
- **Determinism & framing**: Fixed `SEED = 3002`. Measured output bounds:
  - `enemy_marrow_turret.png`: 64x56 RGBA8, clear=60.6%, solid=34.3%, corners=(0, 0, 0, 0), bbox center=(0.500, 0.491).
  - `enemy_plasma_cell.png`: 32x32 RGBA8, clear=50.6%, solid=42.5%, corners=(0, 0, 0, 0), bbox center=(0.500, 0.484).
  - `enemies_b30_contact.png`: 720x360 RGBA8, solid=100.0%.
- **Build time**: ~11s warm (~32s cold).

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b30 -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`), and direct AC alias functions `sizes_and_format()` and `keys_resolve()` passed.
- `timeout 900 tools/run_tests.sh`: **129 scripts, 469/469 tests passed, 11,672 asserts** in 63.56s.
- Cleaned up untracked Godot `.import` files generated during the test run so only the assigned deliverable files are present in the working tree.

## What is left
- Nothing. All deliverables and acceptance checks are complete.

## Assumptions
- `assets/level3/build_enemies.py` and the earlier Level 3 enemy PNGs (`enemy_leech.png`, `enemy_clotter.png`, `enemy_vein_crawler.png`) were not yet present on this base commit, so `assets/level3/build_enemies_b30.py` imports organic mesh, scene, and PNG helpers from `assets/auditions/biomech/build.py` and harmonizes its wet crimson / bile-amber palette with `data/vfx/tints/blood_flesh.tres` and `tests/levels/test_level_3.gd`.
