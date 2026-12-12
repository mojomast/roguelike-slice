# ART-L3E Progress Note — Level 3 Blood-Level Enemy Sprites

## Status
**Done.** All assigned deliverables are generated, verified, and passing both the Python asset contract suite and the full Godot GUT suite.

## Deliverables
- `assets/level3/build_enemies.py` — procedural Blender 4.5 script (data-driven `STYLE`, `ASSETS`, `BUILDERS`, fixed `SEED = 3042`, no addons, no external textures, no network).
- `assets/level3/enemy_leech.png` — `56x40` RGBA 8-bit, transparent background, segmented glistening crimson leech with dark intersegmental creases, bile-amber dorsal pores, and a flared ring-toothed mouth facing `+X`.
- `assets/level3/enemy_clotter.png` — `80x80` RGBA 8-bit, transparent background, swollen pulsing blood sac with branching dark-purple veins, trailing clot tendrils on `-X`, and pressurized glowing bile-amber blisters concentrated toward the `+X` rupture face.
- `assets/level3/enemy_vein_crawler.png` — `72x56` RGBA 8-bit, transparent background, segmented dark chitinous carapace, glowing vein-red fleshy torso/leg joints, four articulated clawed legs, and an open spitting maw with ivory fangs, glowing bile-amber throat, poised acid globule, and bile-amber eyes facing `+X`.
- `assets/level3/enemies_contact.png` — `920x420` RGBA 8-bit contact sheet showing all three enemies at `3x` over a dark blood-red backdrop and `1x` over a split dark/blood-red swatch.
- `tests/assets/test_level3_enemies.py` — acceptance test suite (`sizes_and_format` / `AC-001` and `keys_resolve` / `AC-002`).
- `docs/progress/ART-L3E.md` — this progress note.

## Render Notes
- **Engine & Camera:** Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/build_enemies.py`), `BLENDER_EEVEE_NEXT`, `taa_render_samples = 8`, orthographic side camera at `-Y` looking toward `+Y` with `+X` right and `+Z` up (matching `enemy_sniper` orientation).
- **Supersampling & Outline:** Each sprite renders at `2x` target resolution (`112x80`, `160x160`, `144x112`) with transparent film, downsamples via premultiplied-alpha area averaging in NumPy, and receives a `1px` dark burgundy-black outline (`RGBA (16, 3, 7, 255)`) so silhouettes stay crisp over Level 3 red backgrounds.
- **Materials & Lighting:** Procedural `Principled BSDF` + `ShaderNodeTexNoise` color ramps with high clearcoat (`Coat Weight = 0.75–1.0`, low roughness `0.08–0.24`), emissive bile-amber accents, crimson/vein-red joints, and a 3-sun + wet-glint point light rig.
- **Determinism & Dependencies:** Fixed `SEED = 3042`; pure stdlib + Blender's bundled NumPy for PNG encoding/decoding and contact-sheet compositing (no PIL, no addons, no external files).
- **Godot `.import` files:** Removed all untracked `*.import` files created during `tools/run_tests.sh` so only the 7 assigned files are present in the diff.

## Test Results
1. **Asset contract tests:**
   - Command: `timeout 1500 python3 -m unittest tests.assets.test_level3_enemies -v`
   - Result: **2 / 2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in `13.574s` (including full headless Blender re-render into a temp directory).
   - Direct AC entry points (`sizes_and_format()`, `keys_resolve()`): **passed**.
2. **Full Godot GUT suite:**
   - Command: `timeout 900 tools/run_tests.sh`
   - Result: **127 scripts, 457 / 457 tests passed, 11348 asserts** in `81.277s`.

## What Is Left / Assumptions
- Nothing left within the ART-L3E scope.
- `data/art/` is outside this ticket's file lease; `test_keys_resolve` verifies that `enemy_leech.png`, `enemy_clotter.png`, and `enemy_vein_crawler.png` resolve under `res://assets/level3` using `SkinDef`'s directory scan rules so the Level 3 art-set `.tres` ticket can point `search_dirs` at `res://assets/level3` without changes.
