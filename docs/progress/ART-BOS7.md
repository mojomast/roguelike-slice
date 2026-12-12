# ART-BOS7 Progress Note: boss_seraph_engine

## Summary
Implemented the `boss_seraph_engine` end-boss sprite (384x288, side view facing +X like `enemy_sniper`) in both Level 1 neon synthwave and Level 2 hard-surface pixel art styles using procedural Blender 4.5 scripts, generated the combined review contact sheet (`assets/level2/b24_contact.png`), and added unit tests in `tests/assets/test_b24_art.py`.

## Deliverables Completed
- `assets/level1/extras/build_b24.py` — Imports `assets/level1/extras/build.py` (`extras_build`) and `assets/level1/_shared/neon_style.py` (`neon_style`) without modifying them.
- `assets/level1/extras/boss_seraph_engine.png` — 384x288 RGBA 8-bit transparent PNG (neon synthwave style).
- `assets/level2/build_b24.py` — Imports `assets/level2/build.py` (`level2_build`) and its `hardsurface_pixel` helpers (`hs`) without modifying them.
- `assets/level2/boss_seraph_engine.png` — 384x288 RGBA 8-bit transparent PNG (hard-surface pixel style).
- `assets/level2/b24_contact.png` — 1640x960 RGBA 8-bit side-by-side review contact sheet comparing Level 1 neon (left) and Level 2 pixel (right) at 2x and 1x scales.
- `tests/assets/test_b24_art.py` — Stdlib-only unittest suite with `test_sizes_and_format` (`sizes_and_format`, AC-001) and `test_keys_resolve` (`keys_resolve`, AC-002).

## Render Notes
- **Design**: Radiant angelic war machine facing right (`+X`), vertically symmetric across `Z = 0`:
  - **Central Reactor Eye**: Recessed multi-layered iris (violet/magenta/gold/white in neon; crimson/amber/hot-gold in pixel) with radial filaments/shutter teeth and a vertical slit pupil shifted slightly `+X`.
  - **Sacred Halo**: 12 interlocking segmented halo plates ringing the central reactor core with outward-projecting crown rays and cardinal diamond/glow nodes.
  - **Symmetric Segmented Mechanical Wings**: Upper and lower shoulder pauldrons, articulated two-segment spars with glowing pivot joints, and 7 tapered mechanical feather pinions per wing with plasma center veins and glowing tips.
  - **Right-Facing Silhouette**: Twin forward angelic prow mandibles + central targeting spire on `+X`, balanced by a triple cathedral thruster bank on `-X`.
- **Blender & Determinism**: Rendered headless with Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P <script>`), Eevee (`BLENDER_EEVEE_NEXT`), orthographic side camera, low sample count (4 samples neon with fog-glow glare; 1 sample pixel with nearest-neighbor downscale/upscale), fixed seeds (`SEED = 1024` / `2024`), no network, no addons, no external textures.
- **Measured Sprite Metrics**:
  - `assets/level1/extras/boss_seraph_engine.png`: 384x288, RGBA 8-bit, transparent background (`clear=0.512`, `solid=0.261`), corners `(0, 0, 0, 0)`, subject bbox `(29, 11)-(350, 277)`, center `(0.493, 0.500)`, render time `14.48s`.
  - `assets/level2/boss_seraph_engine.png`: 384x288, RGBA 8-bit, transparent background (`clear=0.558`, `solid=0.442`), corners `(0, 0, 0, 0)`, subject bbox `(36, 12)-(347, 275)`, center `(0.499, 0.498)`, render time `7.37s` (including contact sheet).
  - `assets/level2/b24_contact.png`: 1640x960, RGBA 8-bit, `solid=1.000`.

## Test Results
1. `timeout 1500 python3 -m unittest tests.assets.test_b24_art -v`
   - **Result**: Passed (`2/2` tests: `test_sizes_and_format`, `test_keys_resolve`; AC aliases `sizes_and_format` and `keys_resolve` verified).
2. `timeout 900 tools/run_tests.sh`
   - **Result**: Passed (exit 0).
   - **GUT Counts**: 124 scripts, 448 tests, 447 passing, 1 pre-existing pending (`tests/levels/test_stage_1_b18_hookup.gd::test_stage_1_has_splitter_and_lancer_waves`, unrelated to ART-BOS7), 10,687 assertions, 71.653s.

## Assumptions & What Is Left
- Assumed `boss_seraph_engine` resolves via existing `search_dirs` in `data/art/neon_synthwave.tres` (`res://assets/level1/extras`) and `data/art/hardsurface_pixel.tres` (`res://assets/level2`) without editing shared `.tres` files.
- Untracked Godot `*.import` files generated during headless test import were removed so only the 7 assigned deliverables are present in the working tree.
- Nothing left for ART-BOS7.
