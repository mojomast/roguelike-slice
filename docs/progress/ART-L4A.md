# ART-L4A — Level 4 (CEL SHOCK) Track Parallax Backgrounds (Segments 1-2)

## Status
Done. All 8 parallax layer PNGs, the procedural Blender build script, the contact sheet, and the acceptance test suite are in place and passing.

## Deliverables
- `assets/level4/track/_build_a/build.py` — single headless Blender 4.5 procedural builder (imports `assets/level1/_shared/neon_style.py` via `copy.deepcopy(neon_style.STYLE)` without modifying any shared files; supports `LEVEL4_OUT` override).
- `assets/level4/track/_build_a/contact_sheet.png` (`1920x1080`, 8-bit RGBA) — 2-column (`s01_ink_gate`, `s02_cel_boulevard`) x 5-row (`sky`, `far`, `mid`, `near`, stacked composite) overview sheet.
- Per-segment layers matching `assets/level3/track/` sizes and layer roles (`docs/art/LEVEL_TRACK_SPEC.md`):
  - `assets/level4/track/s01_ink_gate/{sky,far,mid,near}.png` — a giant inked gateway of tapered black calligraphy brush strokes and ink splatters opening onto a saturated pink-to-violet toon sky with cel-shaded clouds, halftone dots, and yellow/cyan cel banners.
  - `assets/level4/track/s02_cel_boulevard/{sky,far,mid,near}.png` — a bouncy cartoon boulevard with leaning rubber-hose towers, striped storefront awnings, festoon pennants, curved S-bent rubber-hose lamp posts with glowing yellow/cyan bell globes, and a perspective-slanted checkerboard road.
- `tests/assets/test_level4_track_a.py` — acceptance tests (`test_sizes_and_format` / `sizes_and_format`, `test_keys_resolve` / `keys_resolve`).

## Render Notes
- **Engine & setup**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level4/track/_build_a/build.py`), `BLENDER_EEVEE_NEXT`, orthographic side camera facing right, 4 TAA samples, glare disabled (`use_glare: False`) with `Standard` / `None` / exposure `0.0` so cel fills and heavy near-black ink contours stay flat and razor-sharp.
- **Determinism**: All procedural variation uses a fixed trigonometric hash (`det_hash`) with constant seeds; no external textures, addons, or network access.
- **Toon cel + halftone styling**: Saturated sRGB-to-linear cel palette (hot pink, sunny yellow, electric cyan, bouncy violet, warm paper cream, and near-black `#0b0712` ink) paired with staggered 45-degree Ben-Day halftone dots applied deterministically in numpy (16 px pitch on sky dividing 1920 evenly; 12 px pitch on continuous panoramas before slicing).
- **Layer geometry & seam continuity**:
  - `sky` (`1920x1080`, factor `0.10`, LOOP): periodic 20-world-unit scenes with 24 px cosine edge seam blend and forced opaque alpha (`edge_diff == 0.000`, `solid == 1.000`). Combat-lane mean brightness is `0.606` (`s01_ink_gate`) and `0.612` (`s02_cel_boulevard`), neighbour jump `0.006` (`< 0.15`) for smooth 384 px crossfades.
  - `far` (`960x1080`, factor `0.25`, STRIP): rendered as one continuous `1728x1080` panorama (1 tile + 128 px bleed) and sliced with exact 192 art px pixel-identical overlap across `s01_ink_gate -> s02_cel_boulevard` (`0` mismatched rows). Clear alpha `34.4%–43.4%`, centered at `(0.499, 0.499)`.
  - `mid` (`1728x1080`, factor `0.50`, STRIP): rendered as one continuous `3264x1080` panorama (2 tiles + 128 px bleed) and sliced with exact 192 art px overlap (`0` mismatched rows). Clear alpha `49.0%–56.2%`, centered at `(0.499, 0.549–0.554)`.
  - `near` (`2496x1080`, factor `0.75`, STRIP): rendered as one continuous `4800x1080` panorama (3 tiles + 128 px bleed) and sliced with exact 192 art px overlap (`0` mismatched rows). Clear alpha `46.0%–65.3%`, centered at `(0.500, 0.499)`, keeping the combat lane open while framing top/bottom with ink-brush arches, checkerboard road, rubber-hose lamp posts, and bunting overhangs.
- **Bullet-lane readability**: `far` and `mid` apply a hue-preserving value cap (`0.66`, `<= 180/255`) across `y = 180..900` art px so the NEON protagonist ship, cyan player shots, and magenta/pink enemy bullets read clearly over the Cel Shock toon palette.
- **Timing & memory**: Full build (8 track PNGs + contact sheet) completed in **65.6 s** wall clock; peak Blender memory **76.30 MB**.

## Test Results
1. `timeout 1500 python3 -m unittest tests.assets.test_level4_track_a -v`
   - Result: **PASSED** — 2/2 tests OK (`test_sizes_and_format`, `test_keys_resolve`), plus direct alias checks `sizes_and_format()` and `keys_resolve()` passed (8.44 s).
2. `timeout 900 tools/run_tests.sh`
   - Result: **PASSED** — 180 scripts, 702/702 passing tests, 15,879 asserts, 343.38 s.

## Assumptions & Open Items
- Layer widths follow the `assets/level3/track/` and `docs/art/LEVEL_TRACK_SPEC.md` contract for non-terminal segments: `sky` `1920x1080`, `far` `960x1080`, `mid` `1728x1080`, `near` `2496x1080`.
- Untracked `.import` files generated during Godot's test import pass were removed so only the 12 assigned deliverables remain in the working tree.
- No open issues.
