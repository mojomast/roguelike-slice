# ART-BOS-L4CORE Progress Note

## What is done
- Created procedural Blender 4.5 build script `assets/level4/build_boss_cores.py` (fixed seed `SEED = 4049`, data-driven `STYLE` config, imports shared helpers from `assets/level1/_shared/neon_style.py` and `assets/level1/extras/build.py` without editing any existing script).
- Rendered both Level 4 'Cel Shock' boss weak-point CORE horizontal 6-frame pulse strips (each frame `53x53`, strip `318x53`, RGBA 8-bit, straight alpha, transparent background) and copied byte-identical outputs to `assets/level1/extras/`:
  - `assets/level4/boss_windup_giant_core.png` & `assets/level1/extras/boss_windup_giant_core.png`
  - `assets/level4/boss_ink_tyrant_core.png` & `assets/level1/extras/boss_ink_tyrant_core.png`
- Assembled `assets/level4/boss_cores_contact.png` (`1180x736`, RGBA 8-bit) showing all 6 frames of both cores at 1x and 3x composited over an eye-centered crop of the matching Level 4 boss sprite (`boss_windup_giant.png` and `boss_ink_tyrant.png`), plus the raw 1x `318x53` strips.
- Created unit test suite `tests/assets/test_level4_boss_cores.py` with `Level4BossCoresArt.test_sizes_and_format` and the `sizes_and_format` alias entry point (`AC-001`).

## Render notes
- **Engine & camera:** `BLENDER_EEVEE_NEXT` (8 samples, `Standard` view transform, `film_transparent = True`), orthographic side-view camera on `-Y` looking `+Y` (`Z` up, `ortho_scale = 2.75`), upper-left key sun + cyan fill sun.
- **Cel Shock visual treatment:** 3-band constant-ramp flat cel shading combined with high-intensity emission layers, inverted-hull mesh ink outlines (`#141022`), and a crisp 2 px circular outer black ink contour pass in numpy.
- **`boss_windup_giant_core` (`318x53`):** Rotating 6-tooth hot-pink clockwork bezel (`#ff2e88`), black ink socket ring, blazing sunny-yellow cel iris (`#ffd92e`/`#fff67a`), expanding electric cyan 6-point starburst (`#00e8ff`/`#8cfaff`), scorching white core orb (`#ffffff`), and upper-left comic highlight dot. Smooth cosine pulse across frames 0..5: solid pixels `1115 -> 1189 -> 1311 -> 1385 -> 1323 -> 1179`, bright pixels (`luma >= 220`) `246 -> 381 -> 509 -> 548 -> 509 -> 378`, centered at `(0.491, 0.491)` with 3-6 px transparent margin and zero corner alpha.
- **`boss_ink_tyrant_core` (`318x53`):** Pulsing 8-point hot-pink comic starburst halo with subtle angular wobble, black ink cartoon ring, blazing sunny-yellow tyrant eye body, electric cyan inner energy halo, incandescent white 4-point diamond/slit pupil that widens at peak pulse, and upper-left comic highlight dot. Smooth cosine pulse across frames 0..5: solid pixels `1008 -> 1068 -> 1205 -> 1279 -> 1208 -> 1066`, bright pixels (`luma >= 220`) `253 -> 302 -> 470 -> 501 -> 470 -> 302`, centered at `(0.491, 0.491)` with 5-7 px transparent margin and zero corner alpha.
- **Render time:** `54.05s` headless via `blender -b --factory-startup -noaudio -P assets/level4/build_boss_cores.py`.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level4_boss_cores -v`: **1/1 passed** (`0.424s`), `sizes_and_format()` alias verified `OK`.
- `timeout 1500 python3 -m unittest tests.assets.test_level4_boss_l4m -v`: **2/2 passed** (`0.430s`).
- `timeout 900 tools/run_tests.sh`: **PASS** (exit code `0`) — 229 scripts, 875 tests, **874 passing**, 1 pending (`test_impulse_semantics_match_cpu`, RenderingDevice unavailable headless), 0 failing, 29166 asserts (`170.819s`).

## What is left
- Nothing for this ticket. Wiring the new core sprite keys into `data/bosses/*.tres` and `docs/ASSET_CONTRACT.md` is intentionally out of scope (separate ticket).

## Assumptions
- Followed `Files you may change` / `Deliverables` for the progress note path (`docs/progress/ART-BOS-L4CORE.md`) and test path (`tests/assets/test_level4_boss_cores.py`).
- Removed untracked `.import` and `.uid` files generated during `godot --headless --import` so only the 8 assigned files are present in the working tree diff.
