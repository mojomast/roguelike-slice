# ART-BOS12 Progress Note: Aneurysm (Level 3 Blood Mid-Boss)

## What Is Done
- Added procedural Blender build script `assets/level3/build_boss_b44.py` (imports shared palette, shader, geometry, and compositing helpers from `assets/level3/build_boss_b29.py`, `assets/level1/_shared/neon_style.py`, and `assets/level1/extras/build.py` without modifying any existing script).
- Rendered `assets/level3/boss_aneurysm.png` (280x250, 8-bit RGBA, transparent background, facing `+X`) and wrote the identical image to `assets/level1/extras/boss_aneurysm.png`.
- Generated 1x/2x contact sheet `assets/level3/boss_b44_contact.png` (1152x620, 8-bit RGBA) showing `boss_aneurysm.png` at 1x (280x250) and 2x (560x500) on a deep blood-maroon backdrop.
- Added stdlib acceptance test suite `tests/assets/test_level3_boss_b44.py` implementing `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).

## Render Notes
- **Engine & Camera**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level3/build_boss_b44.py`), `BLENDER_EEVEE_NEXT`, 8 TAA render samples, orthographic pure side view from `-Y` looking `+Y` with `Z` up, `frame_width = 5.25`, `margin = 1.04`, `xcenter = 0.0`, `zcenter = 0.0`, transparent film (`AgX - Medium High Contrast`, exposure `0.15`).
- **Determinism**: Fixed seed `SEED = 4401`; all geometry, palette, lighting, and framing constants are data-driven in top-level `STYLE` and `ASSETS` dictionaries.
- **Silhouette & Palette**: Swollen translucent red vessel wall (`surface_render_method = "BLENDED"`, Fresnel-driven thin translucent center and thick wet crimson rim) bulging like an over-pressurized balloon; thin stretched veined skin with branching surface capillaries hugging the dome; dark coagulated blood clots and clot strands suspended inside the translucent cavity; a bright glowing bile-amber/hot-orange weak-point vessel knot and shunt trunks at the centre; a rear `-X` arterial feeding stalk with muscular constriction cuffs and trailing tendrils; a forward-facing `+X` flared arterial valve-nozzle with pressurized lumen, clasps, and bile-amber pressure pustules; and a 2 px dark blood-ink silhouette outline.
- **Measured Sprite Metrics**:
  - `assets/level3/boss_aneurysm.png` and `assets/level1/extras/boss_aneurysm.png` (byte-identical): `280x250`, PNG color type 6 (8-bit RGBA), `clear = 0.577`, `solid = 0.414`, subject bounding box `(7, 23)-(263, 225)`, normalized center `(0.482, 0.496)`, all 4 corners alpha `0`.
  - `assets/level3/boss_b44_contact.png`: `1152x620`, PNG color type 6 (8-bit RGBA), `solid = 1.000`.
  - Total render time: `71.01s`.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_boss_b44 -v`: **2 passed, 0 failed** (`0.553s`) — `test_sizes_and_format` and `test_keys_resolve` pass (alias entry points `sizes_and_format` and `keys_resolve` also verified).
- `timeout 900 tools/run_tests.sh`: **693 passed, 0 failed** across **177 scripts** (**15,749 asserts**, `125.124s`).
- Untracked Godot `*.import` files and unrelated `.uid` files generated during the headless import pass were cleaned up so only the 6 assigned deliverables appear in the working tree.

## What Is Left
- None. All deliverables exist, acceptance tests and the full GUT suite pass, and only assigned files are changed.

## Assumptions
- Used exact sprite dimensions `280x250` (matching the spec "about 280x250").
- Wrote the identical blood-palette PNG to both `assets/level3/boss_aneurysm.png` and `assets/level1/extras/boss_aneurysm.png` as specified ("Write it to assets/level3/ and the same image to assets/level1/extras/"), so `boss_aneurysm` resolves in both `blood_flesh` and `neon_synthwave`.
