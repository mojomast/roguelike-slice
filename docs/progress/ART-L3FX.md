# ART-L3FX Progress Note

## What is done
- Created procedural headless Blender build script `assets/level3/setpieces/build.py` importing `neon_style` from `assets/level1/_shared` without modifying any shared files or other styles' build scripts.
- Rendered all 5 Level 3 blood-level set-piece sprites and the contact sheet with Blender 4.5.17 LTS (`BLENDER_EEVEE_NEXT`, 6 samples, orthographic side camera facing `+X` with `sensor_fit = "HORIZONTAL"`, transparent film, `FOG_GLOW` glare, deterministic fixed seed `307`, and a 2px numpy dark maroon-black outline post-pass so every silhouette reads crisply over red blood backgrounds):
  - `assets/level3/setpieces/blood_fall.png` (`192x480`, RGBA 8-bit): pouring glossy crimson blood column from a fleshy arterial spout with wet specular streaks, falling crimson/bile droplets, and churning frothy splash foam at the bottom (`clear=0.544`, `solid=0.412`, center `(0.503, 0.477)`).
  - `assets/level3/setpieces/heart_valve.png` (`256x192`, RGBA 8-bit): lobed muscular cardiac valve collar with 3 glossy fleshy leaflets, deep crimson/bile-amber inner glow, and taut fibrous chordae tendineae anchoring to papillary nodes (`clear=0.440`, `solid=0.528`, center `(0.500, 0.500)`).
  - `assets/level3/setpieces/vein_cluster.png` (`240x160`, RGBA 8-bit): knotted intertwined wet arterial vessels and glowing crimson/bile-amber capillaries with swollen bioluminescent junction blisters (`clear=0.617`, `solid=0.322`, center `(0.498, 0.487)`).
  - `assets/level3/setpieces/pus_bubble.png` (`128x128`, RGBA 8-bit): swollen translucent bile-amber sac (`BLENDED` alpha) over an inflamed fleshy basal crater with suspended dark sediment, glowing core, stretched capillaries, and a sharp wet specular crescent (`clear=0.507`, `solid=0.442`, center `(0.496, 0.504)`).
  - `assets/level3/setpieces/bone_arch.png` (`320x240`, RGBA 8-bit): ossified ribcage-like bone arch with 9 curved ribs, dorsal vertebral spurs, glowing crimson/bile marrow joints, and wet crimson sinew webbing (`clear=0.697`, `solid=0.239`, center `(0.498, 0.504)`).
  - `assets/level3/setpieces/contact_sheet.png` (`1600x900`, RGBA 8-bit): scaled preview of all 5 set-pieces framed over a dark crimson blood-level grid backdrop.
- Added `tests/assets/test_level3_setpieces.py` (stdlib-only + `tests.assets.audition_check`) with `test_sizes_and_format` / `sizes_and_format` (AC-001) and `test_keys_resolve` / `keys_resolve` (AC-002).
- Removed untracked Godot `*.import` files created during headless import so only the 9 assigned files appear in `git status`.

## Render notes
- **Engine & pipeline**: `blender -b --factory-startup -noaudio -P assets/level3/setpieces/build.py` (Blender 4.5.17 LTS, `BLENDER_EEVEE_NEXT`, 6 TAA samples, `Standard` view transform with `Medium High Contrast` look, `exposure = -0.25`, `FOG_GLOW` glare threshold `1.05` / mix `-0.55`).
- **Compositing & outline**: Blender's bundled `numpy` (`1.26.4`) is used for the 2px dark maroon-black outer contour (`#120205`) and contact-sheet assembly (Pillow is not installed in the sandbox Python/Blender environment). Corner 2px margins are kept strictly transparent (`alpha = 0`).
- **Timing**: ~84s cold first run, ~33-35s warm run for all 5 sprites + contact sheet.
- **Visual tuning**: Tuned sun/point light energies and exposure down from the initial pass so crimson/flesh bases stay deep and glossy (`meanRGB ~ (155, 63-88, 74-94)`) while specular highlights, foam, and bile-amber glows pop with high contrast against Level 3's crimson track backgrounds (`data/levels/tracks/level_3_track.tres`, `data/levels/palettes/blood_flesh.tres`).

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_setpieces -v`: **PASSED** (2/2 tests passed in 32.964s: `test_sizes_and_format`, `test_keys_resolve`, including full headless Blender re-render into a temp directory via `LEVEL3_OUT`).
- `timeout 900 tools/run_tests.sh`: **PASSED** (469/469 tests passed, 129 scripts, 11,672 asserts, 77.016s).

## What is left
- Nothing for ART-L3FX; all deliverables and acceptance criteria are complete and verified.

## Assumptions
- `assets/level3/track/` does not yet exist on this branch; palette and contrast decisions were grounded in `data/levels/tracks/level_3_track.tres`, `data/levels/palettes/blood_flesh.tres`, `data/vfx/tints/blood_flesh.tres`, and `data/art/blood_flesh.tres`.
- `data/art/blood_flesh.tres` already declares `root_dir = "res://assets/level3"`, and `SkinDef._scan_dir()` scans recursively up to depth 4, so all 5 PNGs in `assets/level3/setpieces/` resolve cleanly without modifying `data/art/blood_flesh.tres`.
- Because `PIL` is not installed in Blender's embedded Python in this sandbox, `assets/level3/setpieces/build.py` uses Blender's built-in `numpy` and `bpy.data.images` for post-processing and contact-sheet compositing (matching `assets/level1/extras/build.py`).
