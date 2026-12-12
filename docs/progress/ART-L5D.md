# ART-L5D — Level 5 (Hive Forge) Track Parallax Backgrounds (Segments 7–8)

## What is done

- Created procedural headless Blender 4.5 + numpy track renderer at `assets/level5/track/_build_d/build.py`.
  - Imports `assets/level1/_shared/neon_style.py` and extends `STYLE` with a biomechanical Hive Forge palette (dark iron/sinew shadows, wet sinew tendons, ribbed bone ivory, brushed chrome throat plates and pistons, oxidised verdigris & tarnished copper, green-amber glow, and translucent steam plumes).
  - Supports `LEVEL5_OUT` env var for redirected output and uses deterministic trigonometric hashing (`det_hash`) with fixed seeds.
- Rendered all 8 full-length horizontal parallax PNGs (8-bit non-interlaced RGBA, sRGB) plus the 2x5 layer/composite `assets/level5/track/_build_d/contact_sheet.png` (`1920x1080`):
  - **`s07_chrome_gullet`** (chrome gullet of ribbed throat plates, hydraulic pistons, wet sinew ligaments, and angled steam vents):
    - `sky.png` (`1920x1080`, opaque LOOP, `edge_diff=0.00`, bullet-lane mean `0.325`)
    - `far.png` (`960x1080`, RGBA STRIP, `clear=38.8%`, `solid=52.8%`, bullet-lane mean `0.412`, `cx=0.498`)
    - `mid.png` (`1728x1080`, RGBA STRIP, `clear=43.4%`, `solid=47.2%`, bullet-lane mean `0.539`, `cx=0.499`)
    - `near.png` (`2496x1080`, RGBA STRIP, `clear=61.1%`, `solid=32.9%`, bullet-lane mean `0.593`, `cx=0.499`)
  - **`s08_core_arena`** (boss arena: open forge-heart chamber with oxidised copper & bone buttresses, hydraulic locking jaws, and a giant concentric core socket):
    - `sky.png` (`1920x1080`, opaque LOOP, `edge_diff=0.00`, bullet-lane mean `0.338`)
    - `far.png` (`2400x1080`, RGBA STRIP, `clear=39.0%`, `solid=53.0%`, bullet-lane mean `0.408`, `cx=0.499`)
    - `mid.png` (`2688x1080`, RGBA STRIP, `clear=56.7%`, `solid=37.1%`, bullet-lane mean `0.518`, `cx=0.499`)
    - `near.png` (`2976x1080`, RGBA STRIP, `clear=67.2%`, `solid=26.9%`, bullet-lane mean `0.583`, `cx=0.499`)
- Created `tests/assets/test_level5_track_d.py` implementing `test_sizes_and_format` (AC-001) and `test_keys_resolve` (AC-002).

## Render notes

- Engine: `BLENDER_EEVEE_NEXT`, 2 TAA samples, orthographic side camera (`96 art px = 1.0 world unit`, `11.25` world units tall), `Standard` view transform with `Medium High Contrast` look and `FOG_GLOW` compositor glare (`LOW` quality, `threshold=0.54`, `mix=-0.26`).
- Continuity: `far`, `mid`, and `near` are each rendered as one continuous panorama across `s07_chrome_gullet -> s08_core_arena` in horizontal tiles with `192 px` glare bleed per side, quantized once, and sliced with **192 pixel-identical art px** (`2 * 96 px`) overlap between consecutive segments (`0` mismatched rows across all seams). `sky` tiles repeat periodic geometry across `[-W, 0, +W]` with `192 px` glare bleed and cosine seam blending (`edge_diff=0.00`, neighbour brightness jump `0.013`).
- Bullet-lane readability: all STRIP layers apply a hue-preserving value cap (`0.62`) in the combat lane (`y_art = 180..900`) and keep the top row transparent (`max alpha = 0`) so the neon protagonist ship and cyan/magenta projectiles read cleanly.
- Total headless Blender render time: **64.2 seconds** (`blender -b --factory-startup -noaudio -P assets/level5/track/_build_d/build.py`).

## Test results

- `timeout 1500 python3 -m unittest tests.assets.test_level5_track_d -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 9.37s.
- `timeout 900 tools/run_tests.sh`: **730/730 GUT tests passed** (189 scripts, 16368 asserts) in 157.51s.

## What is left

- None for ART-L5D. All 12 assigned deliverables are created and validated.

## Assumptions

- `s08_core_arena` is the final boss arena segment of Level 5 (matching `s08_core_arena` in `docs/art/LEVEL_TRACK_SPEC.md` and `s06_womb_arena` in `assets/level3/track/`), using widened STRIP dimensions (`far=2400x1080`, `mid=2688x1080`, `near=2976x1080`) so slow parallax layers still fill the screen when the camera parks at the boss arena.
- Untracked Godot `.import` and `.uid` files generated during the `--import` pass of `tools/run_tests.sh` were removed so only the 12 assigned deliverables remain in the working tree.
