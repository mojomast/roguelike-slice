# ART-AMB-L2 progress: level 2 ambient particle art

## Done

- Added `assets/level2/ambient/build.py`, a deterministic self-contained Blender Python builder for the Iron Lattice ambient specks. It configures a transparent low-sample Eevee orthographic particle stage and composites the final pixel-art frames with numpy inside Blender's Python; no addons, network access, external textures, or source images are used.
- Rendered the three requested eight-frame RGBA strips, each exactly 256x32 (eight 32x32 cells):
  - `ambient_a_strip.png`: subtle slow metal motes in a small cyclic drifting cluster.
  - `ambient_b_strip.png`: a medium rust flake with continuous gentle rotation, chipped steel edge and restrained flicker.
  - `ambient_c_strip.png`: a larger hot bolt/rivet accent with soft amber glow and two small ember grains.
- Added `contact_sheet.png` at exactly 1600x900. Each strip is shown at 1x on both dark and mid-grey panels, and the full strip is shown at 4x nearest-neighbour across the split dark/mid-grey panel.
- Added `assets/level2/ambient/NOTES.md` with usage, palette, looping and rebuild notes.
- Added `tests/assets/test_level2_ambient.py`. The unittest checks exact PNG sizes, RGBA 8-bit headers, transparent frame corners, non-empty centred subjects in every frame, per-frame motion, all frames being distinct, first/last-frame loop similarity, and the support files. It uses Pillow when available and the repository's stdlib PNG reader as a fallback because the minimal sandbox Python does not ship Pillow.

## Test results observed

- `timeout 1500 python3 -m unittest tests.assets.test_level2_ambient -v`
  - Ran 1 test in 0.025 s: **OK**.
- `timeout 900 tools/run_tests.sh`
  - Godot 4.8.stable, GUT 9.7.1.
  - 370 scripts, 1589 tests, **1586 passing**, 3 pending/risky, 85075 asserts, exit code 0.
  - The 3 pending tests are the existing `tests/gpu_fx/test_neon_storm.gd` RenderingDevice-unavailable pendings in the headless environment.
- Rebuild determinism check: two consecutive headless Blender builds produced identical SHA-256 hashes for all four PNGs.
- Build time after warm shader/cache startup: 0.8 s wall-clock end-to-end (`blender -b --factory-startup -noaudio -P assets/level2/ambient/build.py`); the script's internal generation timer reported about 0.24 s on the first build.

## Left / assumptions

- Nothing is wired into `data/`, scenes, `SkinDef` key maps, or gameplay, per the ticket; a later ticket can choose the runtime keys and placement.
- The strips intentionally use the exact ticket filenames rather than the repository's usual `_strip<N>` suffix.
- Ambient A is deliberately subtle because it is background/foreground dust; Ambient C is the only strong/glowing accent.
- Generated Godot `.import` files and unrelated `.uid` files produced by the import/test pass were removed so the remaining diff contains only this ticket's assigned files.
