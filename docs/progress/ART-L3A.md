# ART-L3A — Level 3 (BLOOD) Track Parallax Backgrounds (Segments 1-3)

## Status
Done. All 12 parallax layer PNGs, the procedural Blender build script, the contact sheet, and the acceptance test suite are in place and passing.

## Deliverables
- `assets/level3/track/_build_a/build.py` — single headless Blender 4.5 procedural builder (imports `assets/level1/_shared/neon_style.py` via `copy.deepcopy(neon_style.STYLE)` without modifying any shared files; supports `LEVEL3_OUT` override).
- `assets/level3/track/_build_a/contact_sheet.png` (`1920x1080`, 8-bit RGBA) — 3-column (`s01_vein_gate`, `s02_artery_tunnel`, `s03_heart_chamber`) x 5-row (`sky`, `far`, `mid`, `near`, stacked composite) sheet.
- Per-segment layers matching `assets/level1/track/` sizes and layer roles (`docs/art/LEVEL_TRACK_SPEC.md`):
  - `assets/level3/track/s01_vein_gate/{sky,far,mid,near}.png` — entering a giant blood vessel: ribbed crimson tunnel walls, pulsing veins, bile-amber gland nodes, hanging blood drips, shallow floor blood pools.
  - `assets/level3/track/s02_artery_tunnel/{sky,far,mid,near}.png` — fast-flowing blood river along the bottom with wet specular crests and bile-amber bubbles, branching artery orifices, and angled bicuspid valve flaps.
  - `assets/level3/track/s03_heart_chamber/{sky,far,mid,near}.png` — cavernous heart with sweeping muscular vaults, interwoven striated cardiac muscle fibres, translucent dripping membranes, and glistening blood pools.
- `tests/assets/test_level3_track_a.py` — acceptance tests (`test_sizes_and_format` / `sizes_and_format`, `test_keys_resolve` / `keys_resolve`).

## Render Notes
- **Engine & setup**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/track/_build_a/build.py`), `BLENDER_EEVEE_NEXT`, orthographic side camera facing right, 2 TAA samples, `FOG_GLOW` compositor glare (`LOW` quality, threshold `0.52`, mix `-0.22`), `Standard` / `Medium High Contrast` / exposure `0.25` inherited from `neon_style.py`.
- **Determinism**: All procedural variation uses a fixed trigonometric hash (`det_hash`) with constant seeds; no external textures, addons, or network access.
- **Layer geometry & seam continuity**:
  - `sky` (`1920x1080`, factor `0.10`, LOOP): periodic 20-world-unit scenes with 24 px cosine edge seam blend and forced opaque alpha (`edge_diff == 0.0`, `solid == 1.0`). Combat-lane mean brightness is `0.348–0.386` across `s01..s03` (neighbour jump `<= 0.038`) for smooth 384 px crossfades.
  - `far` (`960x1080`, factor `0.25`, STRIP): rendered as one continuous `2496x1080` panorama (1 tile + 128 px glare bleed) and sliced with exact 192 art px pixel-identical overlap across `s01->s02` and `s02->s03` (`0` mismatched rows). Clear alpha `38.2%–48.4%`.
  - `mid` (`1728x1080`, factor `0.50`, STRIP): rendered as one continuous `4800x1080` panorama (2 tiles + 128 px bleed) and sliced with exact 192 art px overlap (`0` mismatched rows). Clear alpha `42.9%–49.0%`.
  - `near` (`2496x1080`, factor `0.75`, STRIP): rendered as one continuous `7104x1080` panorama (3 tiles + 128 px bleed) and sliced with exact 192 art px overlap (`0` mismatched rows). Clear alpha `60.1%–63.3%`, keeping the combat lane open while framing top/bottom with visceral crimson anatomy, blood pools, river, and drips.
- **Bullet-lane readability**: `far` and `mid` apply a hue-preserving value cap (`0.66`, `<= 180/255`) across `y = 180..900` art px so cyan player shots and hot-pink/magenta enemy bullets read clearly over the Blood palette.
- **Timing & memory**: Full build (12 track PNGs + contact sheet) completed in **65.9 s** wall clock; peak Blender memory **136.9 MB**.

## Test Results
1. `timeout 1500 python3 -m unittest tests.assets.test_level3_track_a -v`
   - Result: **PASSED** — 2/2 tests OK (`test_sizes_and_format`, `test_keys_resolve`), plus direct alias checks `sizes_and_format()` and `keys_resolve()` passed (8.47 s).
2. `timeout 900 tools/run_tests.sh`
   - Result: **PASSED** — 127 scripts, 457/457 passing tests, 11,348 asserts, 78.15 s.

## Assumptions & Open Items
- Layer widths follow the Level 1 track contract (`docs/art/LEVEL_TRACK_SPEC.md` and `assets/level1/track/s01..s03`): `sky` `1920x1080`, `far` `960x1080`, `mid` `1728x1080`, `near` `2496x1080`, since segments 1-3 are non-terminal segments of Level 3.
- Untracked `.import` files generated during Godot's test import pass were removed so only the 16 assigned deliverables remain in the working tree.
- No open issues.
