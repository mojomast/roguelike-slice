# ART-BOS10 Progress Note: Leech Queen (Level 3 Blood Mid-Boss)

## What Is Done
- Added procedural Blender build script `assets/level3/build_boss_b35.py` (imports shared palette, shader, geometry, and compositing helpers from `assets/level3/build_boss_b29.py`, `assets/level1/_shared/neon_style.py`, and `assets/level1/extras/build.py` without editing any existing script).
- Rendered `assets/level3/boss_leech_queen.png` (288x224, 8-bit RGBA, transparent background, facing `+X`) and wrote the identical image to `assets/level1/extras/boss_leech_queen.png`.
- Generated 1x/2x contact sheet `assets/level3/boss_b35_contact.png` (1152x576, 8-bit RGBA) showing `boss_leech_queen.png` at 1x (288x224) and 2x (576x448) on a deep blood-maroon backdrop.
- Added stdlib acceptance test suite `tests/assets/test_level3_boss_b35.py` implementing `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).

## Render Notes
- **Engine & Camera**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level3/build_boss_b35.py`), `BLENDER_EEVEE_NEXT`, 8 TAA render samples, orthographic pure side view from `-Y` looking `+Y` with `Z` up, `frame_width = 5.50`, `margin = 1.04`, `xcenter = -0.16`, `zcenter = -0.09`, transparent film (`AgX - Medium High Contrast`, exposure `0.15`).
- **Determinism**: Fixed seed `SEED = 3501`; all geometry, palette, lighting, and framing constants are data-driven in top-level `STYLE` and `ASSETS` dictionaries.
- **Silhouette & Palette**: Bloated 6-segment leech matriarch facing right (`+X`) with dark scab-crust inter-segmental constriction rings, pulsing arterial flank veins, a forward-facing concentric 12-tooth ring maw with glowing arterial throat, two swollen glowing flank egg sacs (`+Z` and `-Z`) filled with clustered bile-amber ova and clasped by dark fibrin straps, dripping glossy bile-amber slime strands and hanging droplets, and a 2 px dark blood-ink silhouette outline.
- **Measured Sprite Metrics**:
  - `assets/level3/boss_leech_queen.png` and `assets/level1/extras/boss_leech_queen.png` (byte-identical): `288x224`, PNG color type 6 (8-bit RGBA), `clear = 0.579`, `solid = 0.411`, subject bounding box `(15, 18)-(272, 205)`, normalized center `(0.498, 0.498)`, all 4 corners alpha `0`.
  - `assets/level3/boss_b35_contact.png`: `1152x576`, PNG color type 6 (8-bit RGBA), `solid = 1.000`.
  - Total render time: `~8.2s` (warm shader cache) / `~30.3s` (cold).

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_boss_b35 -v`: **2 passed, 0 failed** (0.428s) — `test_sizes_and_format` and `test_keys_resolve` pass.
- `timeout 900 tools/run_tests.sh`: **551 passed, 0 failed** across **148 scripts** (**13,224 asserts**, 68.703s).
- Untracked Godot `*.import` files generated during the headless import pass were cleaned up so only the 6 assigned deliverables appear in the working tree.

## What Is Left
- None. All deliverables exist, acceptance tests and the full GUT suite pass, and only assigned files are changed.

## Assumptions
- Used exact sprite dimensions `288x224` (matching the spec "about 288x224" and sister mid-boss `boss_hive_mother`).
- Wrote the identical blood-palette PNG to both `assets/level3/boss_leech_queen.png` and `assets/level1/extras/boss_leech_queen.png` as specified ("Write it to assets/level3/ and the same image to assets/level1/extras/"), so `boss_leech_queen` resolves in both `blood_flesh` and `neon_synthwave`.
