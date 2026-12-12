# ART-BOS11 — Level 3 Mid-Boss: Plaque Titan

## Status
Done. All deliverables are generated, verified, and green across both asset acceptance tests and the full GUT test suite.

## Deliverables
- `assets/level3/build_boss_b41.py` — Deterministic headless Blender 4.5 procedural build script (`SEED = 4101`). Imports shared helpers from `assets/level3/build_boss_b29.py`, `assets/level1/_shared/neon_style.py`, and `assets/level1/extras/build.py` without modifying any existing scripts.
- `assets/level3/boss_plaque_titan.png` — `300x240`, 8-bit RGBA PNG, straight alpha, transparent background, hull facing right (`+X`).
- `assets/level1/extras/boss_plaque_titan.png` — Identical `300x240` 8-bit RGBA copy so `boss_plaque_titan` resolves under both `data/art/blood_flesh.tres` and `data/art/neon_synthwave.tres`.
- `assets/level3/boss_b41_contact.png` — `1200x600`, 8-bit RGBA contact sheet showing `boss_plaque_titan.png` at 1x (`300x240`) and 2x (`600x480`) scale over a blood-maroon backdrop.
- `tests/assets/test_level3_boss_b41.py` — Stdlib unittest verifying exact sizes, 8-bit RGBA format, transparent background, non-empty centred subject, byte-identical copies across `level3` and `level1/extras`, contact sheet integrity, and skin key resolution (`sizes_and_format` and `keys_resolve` entry points).

## Render Notes
- **Command:** `blender -b --factory-startup -noaudio -P assets/level3/build_boss_b41.py`
- **Engine & Camera:** Blender 4.5.17 LTS, `BLENDER_EEVEE_NEXT`, 8 TAA samples, AgX Medium High Contrast (`exposure = 0.15`), orthographic side camera on `-Y` looking `+Y` (`Z` up), `frame_width = 5.50`, `margin = 1.04`, `film_transparent = True`, render time ~26.5s.
- **Design & Silhouette:** Hulking calcified artery blockage facing right (`+X`) built from a dark-red wet arterial tissue core and anchor collars armoured with layered cracked yellow-white calcified plaque plates, dark recessed fracture seams, forward calcified ram spurs, trailing rear fibrin tendrils, **one prominent glowing cracked armour plate** on the central-forward flank with blazing amber-gold fissure seams, and hanging viscous bile-amber fatty-deposit globules and drip strands.
- **Post-process:** 2px dark blood-ink silhouette outline via `build_boss_b29.apply_silhouette_outline(..., "blood")`.
- **Measured Sprite Metrics (`boss_plaque_titan.png`):**
  - Size: `300x240`, RGBA 8-bit (`color_type = 6`)
  - Alpha coverage: `56.7%` clear, `42.3%` solid
  - Subject bounding box: `(11, 33)` to `(270, 224)` (margins L:11, R:29, T:33, B:15 px), normalised centre `(0.468, 0.535)`.

## Test Results
1. `timeout 1500 python3 -m unittest tests.assets.test_level3_boss_b41 -v`
   - **2/2 passed** (`test_keys_resolve`, `test_sizes_and_format`) in `0.525s`.
2. `timeout 900 tools/run_tests.sh`
   - **166 scripts, 660/660 tests passed, 15,204 asserts** in `60.484s` (exit 0).

## What Is Left
- Nothing for ART-BOS11. Gameplay wiring (`data/bosses/` and `docs/ASSET_CONTRACT.md` key entry) belongs to the corresponding gameplay ticket.

## Assumptions
- Sprite size set to exact `300x240` per spec ("about 300x240"), matching the blood mid-boss scale family (`boss_clot_colossus` `256x224`, `boss_leech_queen` `288x224`, `boss_heart_of_the_vein` `352x320`).
- Untracked `.import` files and unrelated `.uid` files generated during headless `godot --import` were removed so the working tree contains only the six assigned deliverables.
