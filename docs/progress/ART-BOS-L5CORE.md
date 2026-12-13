# Progress Note: ART-BOS-L5CORE

## What Is Done
- Created procedural Blender 4.5 build script `assets/level5/build_boss_cores.py` (deterministic, `SEED = 5601`, data-driven `STYLE`/`ASSETS` config at top, no network/addons/external textures). Imports shared helpers from `assets/level1/_shared/neon_style.py`, `assets/level1/extras/build.py`, and `assets/level3/build_boss_b29.py` without modifying any existing scripts or data files.
- Rendered both Level 5 'Hive Forge' boss weak-point CORE sprites (horizontal 6-frame pulse strips, each frame 53x53, total 318x53, RGBA 8-bit, transparent background, side view facing `+X`):
  - `assets/level5/boss_hive_guardian_core.png` and identical copy `assets/level1/extras/boss_hive_guardian_core.png`
  - `assets/level5/boss_forge_core_core.png` and identical copy `assets/level1/extras/boss_forge_core_core.png`
- Built `assets/level5/boss_cores_contact.png` (1248x720, RGBA 8-bit) showing all 6 pulse frames of both cores at 1x and 3x composited over eye crops of `boss_hive_guardian.png` and `boss_forge_core.png`.
- Added stdlib-only acceptance unit test `tests/assets/test_level5_boss_cores.py` (with `sizes_and_format` entry point for AC-001) verifying every owned PNG: exact dimensions, RGBA 8-bit format, transparent background & corners, non-empty centered subject per 53x53 frame, high peak brightness, smooth pulse progression across frames 0..5, byte-identical copies in `assets/level1/extras/`, and contact sheet integrity.

## Render Notes
- Engine: `BLENDER_EEVEE_NEXT`, 8 samples, orthographic side-view camera (`ortho_scale = 2.75`, `distance = 18.0`, facing `+X`), `Standard` view transform with `Medium High Contrast` look and `exposure = 0.35`, `film_transparent = True`.
- Render time: ~63.4 s total for all 12 frames + contact sheet in headless Blender 4.5.17 LTS.
- Design:
  - `boss_hive_guardian_core`: ribbed ivory-bone outer orbital collar, gleaming chrome inner eye bezel with forward brow crest, 4 diagonal oxidised-copper & chrome retaining claws, framing a blazing green-amber plasma eye with rotating 3-lobe chartreuse iris arcs and an incandescent yellow-white pupil.
  - `boss_forge_core_core`: dark-iron hexagonal furnace collar, oxidised-copper flange, aged-bone top/bottom pressure arches, gleaming chrome inner aperture with 6 radial retracting hydraulic piston-clamps, framing a molten green-amber furnace plasma core with rotating 6-spoke energy iris and incandescent white-gold center.
- Post-render polish (numpy): 1-px dark socket outline + bounded radial green-amber plasma glow halo (windowed to zero beyond `r = 22.5 px` so all 4 corners of every 53x53 frame remain strictly `alpha = 0`).
- Measured per-frame stats (frames 0..5):
  - `boss_hive_guardian_core`: clear `0.495–0.515`, solid `0.444–0.449`, center `(0.500, 0.491)`, mean visible luminance `0.670 -> 0.691 -> 0.721 -> 0.729 -> 0.721 -> 0.691`, max luminance `1.000`.
  - `boss_forge_core_core`: clear `0.456–0.459`, solid `0.513–0.518`, center `(0.491, 0.491)`, mean visible luminance `0.654 -> 0.676 -> 0.710 -> 0.720 -> 0.710 -> 0.676`, max luminance `1.000`.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_level5_boss_cores -v`: **PASS** (1 test, 0 failures, 0 errors, 0.367s; `sizes_and_format` alias verified).
- `timeout 900 tools/run_tests.sh`: **PASS** (exit 0; 229 scripts, 875 tests: **874 passing**, 1 pending [`test_impulse_semantics_match_cpu` — no RenderingDevice in headless sandbox], 29,166 asserts, 170.2s).

## What Is Left
- None for this ticket. Wiring `core_sprite_key` in `data/bosses/*.tres` and `docs/ASSET_CONTRACT.md` belongs to a separate wiring ticket per spec.

## Assumptions
- Both `boss_hive_guardian` and `boss_forge_core` eye crops for `boss_cores_contact.png` are centered on each boss sprite's core geometry (`(0, 0)` offset), matching `build_boss_l5m.py` (`HiveCoreOuter`) and `build_boss_l5e.py` (`core_center`).
- Generated `.import` and unrelated `.uid` files created by Godot's headless import pass were cleaned up so only the 8 assigned files appear in the working tree diff.
