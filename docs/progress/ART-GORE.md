# ART-GORE Progress Note

## What is done

Created the Level 3 gore texture kit in `assets/level3/gore/` via a single deterministic headless Blender script (`assets/level3/gore/build.py`) and verified all outputs with `tests/assets/test_level3_gore.py`:

- `assets/level3/gore/splat_1.png` .. `splat_4.png` (128x128 RGBA 8-bit): four distinct irregular blood splatter decals with domed maroon/crimson cores, tapered radial streaks, satellite droplets, and sparse bright wet highlights.
- `assets/level3/gore/drip_1.png` .. `drip_2.png` (32x96 RGBA 8-bit): two distinct elongated blood drips with slender/beaded necks and heavy glossy bottom bulbs.
- `assets/level3/gore/gib_1.png` .. `gib_4.png` (32x32 RGBA 8-bit): four distinct small fleshy chunks combining dark red meat with pale bone shards, ribs, and sinew strands.
- `assets/level3/gore/blood_pool.png` (256x96 RGBA 8-bit): side-view glossy viscous blood pool with undulating dark maroon rim, deep crimson meniscus dome, crisp wet specular bands, and flanking droplets.
- `assets/level3/gore/vignette_edge.png` (512x512 RGBA 8-bit): screen-edge blood vignette mask with a 100% clear transparent centre (`max_alpha = 0` in centre third), thick crimson/maroon border masses, creeping tendrils, and nine hanging drips along the top edge.
- `assets/level3/gore/contact_sheet.png` (1600x960 RGBA 8-bit): all 12 assets displayed side-by-side on both dark (left half) and light (right half) backgrounds.
- `tests/assets/test_level3_gore.py`: stdlib-only unittest validating exact pixel sizes, 8-bit RGBA format, transparent backgrounds/corners (and clear centre + bloody edges for `vignette_edge`), non-empty centred subjects, distinct numbered variants, dark/light contact sheet halves, and key resolution under `data/art/blood_flesh.tres` (`sizes_and_format` / AC-001 and `keys_resolve` / AC-002).

## Render notes

- **Engine & setup**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/gore/build.py`), `BLENDER_EEVEE_NEXT`, 4 TAA samples, orthographic side camera (`-Y` looking toward `+Y`, facing `+X`), `film_transparent = True`, `Standard` view transform with `Medium High Contrast` look, 8-bit RGBA PNG output.
- **Materials & lighting**: Procedural glossy `Principled BSDF` materials (`maroon_black`, `maroon_deep`, `crimson_dark`, `crimson_rich`, `blood_bright`, `flesh_dark`, `flesh_mid`, `bone_pale`, `sinew_pale`) with high coat weight (`1.0`) and low coat roughness (`0.035`) lit by three area lights (top-left key, crimson fill, warm rim), accented with sparse `wet_glint` highlight arcs so liquid speculars stay crisp at 32x32 and 128x128.
- **Compositing & determinism**: Fixed per-asset seeds in `SEEDS` and all palette/camera/render constants in `STYLE`. Uses Blender's bundled `numpy` and `bpy.data.images` (no external packages, no addons, no network) for the soft centre feathering pass on `vignette_edge.png` and assembling `contact_sheet.png`. Total build time ~46s.

## Test results

| Command | Result |
|---|---|
| `timeout 1500 python3 -m unittest tests.assets.test_level3_gore -v` | 2/2 passed (`test_sizes_and_format`, `test_keys_resolve`), 1.384s; alias entry points `sizes_and_format()` and `keys_resolve()` verified |
| `timeout 900 tools/run_tests.sh` | 129 scripts, 469/469 tests passed, 11,672 asserts, 97.551s |

## What is left

None. All deliverables exist, pass acceptance and GUT checks, and only assigned files are present in the working tree.

## Assumptions

- `data/art/blood_flesh.tres` already sets `root_dir = "res://assets/level3"`, and `SkinDef._scan_dir` recursively scans subfolders up to depth 4, so all 12 gore PNGs in `assets/level3/gore/` resolve automatically without modifying `data/art/blood_flesh.tres`.
- Untracked Godot `*.import` files generated during headless import were removed so no `.import` files are included in the diff.
