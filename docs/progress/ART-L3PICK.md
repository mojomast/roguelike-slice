# ART-L3PICK Progress Note — Level 3 Blood-Level Pickups

## Status
**Done.** All 7 assigned deliverables are generated, verified, and passing both the Python asset acceptance suite and the full Godot GUT suite.

## Deliverables
- `assets/level3/build_pickups.py` — procedural Blender 4.5 script (data-driven `STYLE`, `ASSETS`, `BUILDERS`, `OUTLINES`, fixed `SEED = 3307`, no addons, no external textures, no network; imports shared blood helpers from `assets/level3/build_enemies.py` and player-side cyan/white accent colors from `assets/level1/_shared/neon_style.py` read-only).
- `assets/level3/capsule.png` — `44x22` RGBA 8-bit (`2`-frame horizontal blink strip, `22x22` per frame, matching the 2-frame count of `assets/level1/pickups/powerup_capsule.png`). Glowing cyan-white power cell held inside a cool ivory bony casing with rib rings and clasp struts. Strictly non-red (`0` red-dominant pixels) so it never reads as an enemy blood bullet; frame 0 shows the calm cyan core (`44` cyan pixels) and frame 1 flashes bright cyan-white with four corner energy beads (`67` differing pixels).
- `assets/level3/pickup_medal.png` — `32x32` RGBA 8-bit, transparent background. Gleaming metallic gold medallion with a raised milled rim, top bail ring, side crest notches, and a faceted glossy ruby heart inset with an upper-left specular glint.
- `assets/level3/pickup_bomb.png` — `32x32` RGBA 8-bit, transparent background. Chunky orange-white armored bomb capsule with a glowing orange-white top primer and a bold dark-vein trefoil biohazard-like mark on the front face.
- `assets/level3/pickups_contact.png` — `920x420` RGBA 8-bit contact sheet showing all three pickups at `3x` and `1x` composited directly over a real Level 3 background crop (`assets/level3/track/s01_vein_gate/sky.png` + `mid.png`).
- `tests/assets/test_level3_pickups.py` — acceptance test suite (`sizes_and_format` / `AC-001` and `keys_resolve` / `AC-002`).
- `docs/progress/ART-L3PICK.md` — this progress note.

## Render Notes
- **Engine & Camera:** Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/build_pickups.py`), `BLENDER_EEVEE_NEXT`, `taa_render_samples = 8`, orthographic side camera on `-Y` looking toward `+Y` (`+X` right, `+Z` up).
- **Supersampling & Outlines:** Each frame renders at `4x` target resolution (`88x88` for capsule frames, `128x128` for medal and bomb) with transparent film, downsamples via premultiplied-alpha area averaging in NumPy, and receives a `1px` dark outline (`RGBA (8, 20, 28, 255)` cool teal-slate for `capsule` so no red tint bleeds into the silhouette; dark burgundy-brown outlines for `pickup_medal` and `pickup_bomb`).
- **Framing & Stability:** `capsule.png` uses a fixed orthographic camera (`center = (0.02, 0.0)`, `ortho_scale = 3.30`) across both blink frames so the silhouette stays locked at `(0.500, 0.500)` with zero jitter between frames.
- **Contact Sheet Background:** Loaded via Blender's `bpy.data.images.load` from `assets/level3/track/s01_vein_gate/sky.png` and `mid.png` (cropped to `920x420`), with a solid dark-blood fallback if track textures are absent.
- **Godot `.import` files:** Removed all untracked `*.import` files created during `tools/run_tests.sh` so only the 7 assigned files appear in `git status`.

## Test Results
1. **Asset contract tests:**
   - Command: `timeout 1500 python3 -m unittest tests.assets.test_level3_pickups -v`
   - Result: **2 / 2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in `28.533s` (including full headless Blender re-render into a temp directory).
   - Direct AC entry points (`sizes_and_format()`, `keys_resolve()`): **passed**.
2. **Full Godot GUT suite:**
   - Command: `timeout 900 tools/run_tests.sh`
   - Result: **148 scripts, 551 / 551 tests passed, 13,224 asserts** in `58.951s`.

## What Is Left / Assumptions
- Nothing left within the ART-L3PICK scope.
- `data/art/blood_flesh.tres` already sets `root_dir = "res://assets/level3"` ahead of `search_dirs = ["res://assets/level2"]`, so `capsule.png`, `pickup_medal.png`, and `pickup_bomb.png` resolve directly from `assets/level3/` without modifying any shared `.tres` files.
- `capsule.png` uses 2 frames at `22x22` each (`44x22` total), matching the 2-frame blink strip of `assets/level1/pickups/powerup_capsule.png` and the `22x22` per-frame logical size in `docs/ASSET_CONTRACT.md`.
