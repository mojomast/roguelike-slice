# ART-BOS-L5E Progress Note

## What Is Done
- Created `assets/level5/build_boss_l5e.py` (procedural Blender 4.5 script, deterministic `SEED = 5501`, headless `blender -b --factory-startup -noaudio -P assets/level5/build_boss_l5e.py`), importing shared helpers from `assets/level1/_shared/neon_style.py`, `assets/level1/extras/build.py`, and `assets/level3/build_boss_b29.py` without modifying any existing scripts.
- Rendered `assets/level5/boss_forge_core.png` (`360x320`, 8-bit RGBA, transparent background, facing `+X`) and wrote the identical image to `assets/level1/extras/boss_forge_core.png`.
- Generated 1x/2x contact sheet `assets/level5/boss_l5e_contact.png` (`1344x760`, 8-bit RGBA) showing `boss_forge_core.png` at 1x (`360x320`) and 2x (`720x640`) on a dark foundry backdrop with oxidised-patina and furnace-amber framing bars.
- Added `tests/assets/test_level5_boss_l5e.py` with `Level5BossL5EArt.test_sizes_and_format`, `Level5BossL5EArt.test_keys_resolve`, and AC alias entry points `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).

## Render Notes
- **Engine & Camera**: Blender 4.5.17 LTS headless, `BLENDER_EEVEE_NEXT` at `8` samples, pure orthographic side camera on `-Y` looking `+Y` (`distance = 18.0`, `frame_width = 6.40`, `margin = 1.05`, `film_transparent = True`, AgX Medium High Contrast, exposure `0.18`). Render + compositing completed in `40.90s`.
- **Silhouette & Style**: Exposed biomechanical furnace core glowing green-amber (`FurnaceOuter` -> `FurnaceAmber` -> `FurnaceHotHeart`) framed inside a thick oxidised-copper containment ring and chrome inner bezel, crossed by two bold ivory bone cage ribs with open negative space. Ringed by 6 chunky radial chrome pistons with iron sleeves, oxidised-copper caps, and alternating green/chartreuse pressure rings; 4 flared dorsal/ventral steam vents; 4 oxidised-copper/chrome coolant valve wheels; wet crimson sinew bundles; a rear glowing coolant reservoir tube; and forward-reaching (`+X`) bone-and-copper baffle jaws with chrome emitter barrels flanking an open firing lane to the core. Finished with a crisp 2-px dark biomechanical silhouette outline (`(0.018, 0.014, 0.020)`) to read cleanly beside the neon protagonist.
- **Pixel Metrics**:
  - `assets/level5/boss_forge_core.png` and `assets/level1/extras/boss_forge_core.png` (byte-identical): `360x320`, PNG color type 6 (8-bit RGBA), `clear = 0.478`, `solid = 0.514`, subject bounding box `(32, 17)-(346, 302)` (margins L32 / R13 / T17 / B17), normalized center `(0.525, 0.498)`, all 4 corners alpha `0`.
  - `assets/level5/boss_l5e_contact.png`: `1344x760`, PNG color type 6 (8-bit RGBA), `solid = 1.000`.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_level5_boss_l5e -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`, plus direct AC aliases `sizes_and_format` and `keys_resolve`), `1.144s`.
- `timeout 900 tools/run_tests.sh`: **745/745 GUT tests passed** across **194 scripts** (**16,799 asserts**, `138.31s`, exit code `0`).

## What Is Left
- None for `ART-BOS-L5E`. Wiring `boss_forge_core` into a future Level 5 `SkinDef` / `BossDef` / `docs/ASSET_CONTRACT.md` entry belongs to separate gameplay/level tickets.

## Assumptions
- Sprite size set to exact `360x320` per spec ("about 360x320").
- Wrote the identical biomech-palette PNG to both `assets/level5/boss_forge_core.png` and `assets/level1/extras/boss_forge_core.png` as specified ("Write it to assets/level5/ and the same image to assets/level1/extras/"), so `boss_forge_core` resolves in `neon_synthwave` (`data/art/neon_synthwave.tres`) and is ready in `res://assets/level5` for Level 5.
- Removed untracked Godot `*.import` sidecar files generated during the headless `--import` pass so only the 6 assigned deliverables appear in the working tree diff.
