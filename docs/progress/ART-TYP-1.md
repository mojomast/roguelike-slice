# ART-TYP-1 Progress Note: Typing Mode UI Art Kit

## What is done
- Created procedural generator `assets/ui/typing/build_typing_ui.py` importing the shared Level 1 neon synthwave palette from `assets/level1/_shared/neon_style.py` (no brown, tan, or rust; all geometry/glow/palette parameters centralized in `STYLE` / `ASSETS`).
- Generated all 12 Typing Mode UI RGBA 8-bit PNG assets plus the 1x contact sheet:
  - `assets/ui/typing/ticker_frame.png` (512x96): translucent dark glass bar with thin neon cyan-to-magenta rim and 24 px 9-slice corner margins; horizontally uniform centre slice.
  - `assets/ui/typing/caret.png` (8x48): bright electric cyan vertical bar with soft glow and hot white-cyan filament.
  - `assets/ui/typing/glyph_shot.png` (40x40): round white/greyscale letter capsule with empty transparent centre (`alpha=0`, mean saturation `0.000` over opaque pixels) for per-level tinting.
  - `assets/ui/typing/deflect_ring.png` (128x128): thin white glowing ring with transparent centre (`alpha=0`, mean saturation `0.000`), tintable.
  - `assets/ui/typing/lock_reticle.png` (96x96): four white corner brackets with soft glow (`alpha=0` centre, mean saturation `0.000`), tintable.
  - `assets/ui/typing/letterbox_bar.png` (1280x96): near-black synthwave bar with a 2 px neon edge on the bottom long side and subtle upward glow.
  - `assets/ui/typing/iris_vignette.png` (1280x720): transparent ~760 px wide centre circle (`centre alpha=0`) fading smoothly to dark synthwave edges.
  - `assets/ui/typing/combo_badge_1.png` .. `combo_badge_5.png` (96x96 each, 2x supersampled for 48 px readability):
    1. Cyan spark
    2. Magenta double chevron
    3. Violet star
    4. Hot-pink flame
    5. White-gold crown burst
  - `assets/ui/typing/typing_ui_contact.png` (1344x1280): all 12 assets composited at 1x on a dark background (with a faint grid behind `iris_vignette` to show transparency).
- Added stdlib-only acceptance tests in `tests/assets/test_typing_ui_art.py` with both `unittest.TestCase` methods and named top-level entry points `sizes_and_format` (AC-001) and `alpha_and_tintable` (AC-002).

## Test results
- `timeout 900 python3 -m unittest tests.assets.test_typing_ui_art -v`: **2/2 passed** (`test_sizes_and_format`, `test_alpha_and_tintable`) in 0.047s.
- Direct named entry points `tests.assets.test_typing_ui_art.sizes_and_format()` and `tests.assets.test_typing_ui_art.alpha_and_tintable()`: **passed**.
- `timeout 900 tools/run_tests.sh` (full Godot 4.8 GUT suite): **PASS** (exit code 0) — **818 passing / 819 total** (216 scripts, 19647 asserts, 1 pending: `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu` because `RenderingDevice` is unavailable headless; 139.4s).

## What is left
- Nothing remaining for ART-TYP-1. All deliverables are generated, tested, and ready for review.

## Assumptions & notes
- The sandbox system `/usr/bin/python3` is stdlib-only (no PIL/numpy), while Blender's bundled Python provides `numpy 1.26.4`. Accordingly:
  - `build_typing_ui.py` uses `numpy` plus a pure-stdlib 8-bit RGBA PNG writer so it runs cleanly under Blender's Python or any Python environment with `numpy` (no external PIL dependency required).
  - `tests/assets/test_typing_ui_art.py` uses only Python stdlib + `tests.assets.audition_check.read_png` so `python3 -m unittest tests.assets.test_typing_ui_art -v` passes under `/usr/bin/python3`.
- Untracked `.import` and `.uid` files created by `godot --import` for unrelated existing project files were removed so `git status` contains strictly the 16 assigned deliverables.
