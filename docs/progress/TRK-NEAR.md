# Progress: TRK-NEAR

## What is done

- Built `assets/level1/track/_build_near/build.py` (procedural Blender 4.5, `BLENDER_EEVEE_NEXT`, 2 TAA samples, orthographic side camera, `FOG_GLOW` glare, deterministic hash seeds, `LEVEL1_OUT` override, inherits `STYLE` from `assets/level1/_shared/neon_style.py`).
- Rendered ONE continuous `19104 x 1080` panorama across all 4 biomes (`neon city` -> `industrial` -> `data storm` -> `boss arena`) in 8 horizontal tiles (`2388` core px + `192` px glare bleed per side = `2772x1080` per tile, peak RAM ~142 MB), stitched in `numpy`, and sliced into all 8 `near.png` STRIP chunks:
  - `assets/level1/track/s01_neon_gate/near.png` (`2496x1080`)
  - `assets/level1/track/s02_neon_boulevard/near.png` (`2496x1080`)
  - `assets/level1/track/s03_foundry_intake/near.png` (`2496x1080`)
  - `assets/level1/track/s04_foundry_stacks/near.png` (`2496x1080`)
  - `assets/level1/track/s05_coolant_trench/near.png` (`2496x1080`)
  - `assets/level1/track/s06_storm_front/near.png` (`2496x1080`)
  - `assets/level1/track/s07_storm_eye/near.png` (`2496x1080`)
  - `assets/level1/track/s08_core_arena/near.png` (`2976x1080`)
- Generated `assets/level1/track/_build_near/contact_sheet.png` (`1920x1080`) and `assets/level1/track/_build_near/NOTES.md`.
- Wrote `tests/assets/test_level1_track_near.py` (stdlib only, checks exact sizes, RGBA 8-bit non-interlaced format, transparency above silhouettes, contact sheet, and pixel-identical 192 art px overlaps across all 7 segment boundaries).

## Test results observed

- `timeout 1500 python3 -m unittest tests.assets.test_level1_track_near -v`:
  - Re-rendered all 8 chunks + contact sheet via Blender into a temp `LEVEL1_OUT` directory and ran `test_build_files`, `test_edges_match`, `test_sizes_and_format`: **3/3 passed** in `71.39s`.
- `LEVEL1_SKIP_RENDER=1 timeout 1500 python3 -m unittest tests.assets.test_level1_track_near -v`:
  - Verified committed PNGs directly: **3/3 passed** in `11.16s`.
- `timeout 900 tools/run_tests.sh`:
  - Full GUT suite: **72 scripts, 296/296 tests passed, 3140 asserts** in `59.86s`.

## What is left

- Nothing; all deliverables and acceptance criteria are complete.

## Assumptions

- `LEVEL1_OUT` points to a track root directory (writing `<LEVEL1_OUT>/<seg_id>/near.png` and `<LEVEL1_OUT>/_build_near/contact_sheet.png`), matching the default `assets/level1/track/` layout when unset.
- Untracked Godot `.import` files generated during `tools/run_tests.sh` `--import` are removed before finishing per ticket rules ("Do not commit Godot .import files").
