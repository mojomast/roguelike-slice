# ART-L3B — Level 3 (BLOOD) Track Parallax Backgrounds (Segments 4–6)

## What is done

- Created procedural headless Blender 4.5 + numpy track renderer at `assets/level3/track/_build_b/build.py`.
  - Imports `assets/level1/_shared/neon_style.py` and extends `STYLE` with a visceral blood-level palette (deep maroon/black sky, dark clotted flesh & marrow-bone silhouettes, glistening wet rose specular highlights, bioluminescent crimson and bile-amber accents).
  - Supports `LEVEL3_OUT` env var for redirected output and uses deterministic trigonometric hashing (`det_hash`) with fixed constants.
- Rendered all 12 full-length horizontal parallax PNGs (8-bit non-interlaced RGBA, sRGB) plus the 3x5 layer/composite `assets/level3/track/_build_b/contact_sheet.png` (`1920x1080`):
  - **`s04_marrow_falls`** (towering bone pillars, cascading blood falls pouring into pools, billowing mist):
    - `sky.png` (`1920x1080`, opaque LOOP, `edge_diff=0.30`, bullet-lane mean `0.279`)
    - `far.png` (`960x1080`, RGBA STRIP, `clear=37.7%`, `solid=52.4%`)
    - `mid.png` (`1728x1080`, RGBA STRIP, `clear=44.2%`, `solid=42.6%`)
    - `near.png` (`2496x1080`, RGBA STRIP, `clear=87.8%`, `solid=11.6%`)
  - **`s05_clot_fields`** (plain of dark clotted blood pools, coagulated mounds, rising bubbles, twisted organic spires):
    - `sky.png` (`1920x1080`, opaque LOOP, `edge_diff=0.33`, bullet-lane mean `0.295`)
    - `far.png` (`960x1080`, RGBA STRIP, `clear=67.1%`, `solid=30.0%`)
    - `mid.png` (`1728x1080`, RGBA STRIP, `clear=76.6%`, `solid=22.4%`)
    - `near.png` (`2496x1080`, RGBA STRIP, `clear=86.6%`, `solid=12.7%`)
  - **`s06_womb_arena`** (boss arena: vast pulsating flesh dome, crisscrossing vein lattice walls, glowing core membrane):
    - `sky.png` (`1920x1080`, opaque LOOP, `edge_diff=0.52`, bullet-lane mean `0.389`)
    - `far.png` (`2400x1080`, RGBA STRIP, `clear=58.8%`, `solid=30.9%`)
    - `mid.png` (`2688x1080`, RGBA STRIP, `clear=62.3%`, `solid=36.8%`)
    - `near.png` (`2976x1080`, RGBA STRIP, `clear=80.5%`, `solid=19.1%`)
- Created `tests/assets/test_level3_track_b.py` implementing `test_sizes_and_format` (AC-001) and `test_keys_resolve` (AC-002).

## Render notes

- Engine: `BLENDER_EEVEE_NEXT`, 2 TAA samples, orthographic side camera (`96 art px = 1.0 world unit`, `11.25` world units tall), `Standard` view transform with `Medium High Contrast` look and `FOG_GLOW` compositor glare (`LOW` quality, `threshold=0.52`, `mix=-0.26`).
- Continuity: `far`, `mid`, and `near` are each rendered as one continuous panorama across `s04 -> s05 -> s06` in horizontal tiles with `192 px` glare bleed per side, then sliced with **192 pixel-identical art px** (`2 * 96 px`) overlap between consecutive segments (`0` mismatched rows across all seams). `sky` tiles repeat periodic geometry across `[-W, 0, +W]` with `192 px` glare bleed for seamless horizontal wrapping (`edge_diff <= 0.52`).
- Total headless Blender render time: **72.0 seconds** (`blender -b --factory-startup -noaudio -P assets/level3/track/_build_b/build.py`).
- Bullet-lane readability: `y_art = 180..900` stays dark/subdued (mean value `< 0.70` across every layer) and mostly transparent in `near` (`80.5%–87.8%` clear) so neon player shots and enemy bullets read cleanly.

## Test results

- `timeout 1500 python3 -m unittest tests.assets.test_level3_track_b -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 9.8s.
- `timeout 900 tools/run_tests.sh`: **457/457 GUT tests passed** (127 scripts, 11348 asserts) in 69.6s.

## What is left

- None for ART-L3B. All 16 assigned deliverables are created and validated.

## Assumptions

- `s06_womb_arena` is treated as the final boss arena segment of Level 3 (matching `s08_core_arena` in `assets/level1/track/` and `docs/art/LEVEL_TRACK_SPEC.md`), using widened STRIP dimensions (`far=2400x1080`, `mid=2688x1080`, `near=2976x1080`) so slow parallax layers still fill the screen when the camera parks at the boss arena.
- Untracked Godot `.import` files generated during the GUT test run were removed per ticket rules ("Do not commit Godot .import files").
