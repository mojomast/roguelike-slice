# ART-POSE45 Progress Note

## What Is Done
- Created `assets/boss_poses_l45.py`, which imports and reuses the existing four boss build scripts (`assets/level4/build_boss_l4m.py`, `assets/level4/build_boss_l4e.py`, `assets/level5/build_boss_l5m.py`, `assets/level5/build_boss_l5e.py`) without modifying them.
- Rendered multi-pose damage strips with pose 0 pixel-identical to the pre-change art on `HEAD` (`mean abs diff = 0.0000` for all four bosses) and escalating phase-matched damage on later poses while keeping the same silhouette, scale, transparent corners, and weak-point alignment:
  - `assets/level4/boss_windup_giant.png` (560x250, 2 poses of 280x250: Windup, Overdrive — missing shoulder pauldron, jagged cracks, comic sparks)
  - `assets/level4/boss_ink_tyrant.png` (1080x320, 3 poses of 360x320: Ink Wash, Brush Burst, Overpaint — escalating fractures, ink leaks, missing mantle plates, glowing overpaint fissures and sparks)
  - `assets/level5/boss_hive_guardian.png` (560x250, 2 poses of 280x250: Hive Volley, Overdrive — stripped dorsal carapace exposing ivory bone ribs, glowing amber seams, venting steam)
  - `assets/level5/boss_forge_core.png` (1080x320, 3 poses of 360x320: Furnace, Pistons, Overheat — exposed bone ribs, glowing amber/molten fissures, stripped fore copper guards, venting steam plumes)
- Copied all four strips byte-identical to `assets/level1/extras/`.
- Generated `assets/poses_contact.png` (1160x1304, RGBA 8-bit) displaying every pose of all four bosses.
- Updated `data/art/level1_keys.tres` with `frame_counts` (`boss_windup_giant: 2`, `boss_ink_tyrant: 3`, `boss_hive_guardian: 2`, `boss_forge_core: 3`) and `loop_frames` (`1` for each of the four keys).
- Updated the four boss rows in `docs/ASSET_CONTRACT.md` with strip sizes and pose counts.
- Added `tests/assets/test_boss_poses_l45.py` (`test_sizes_and_format`, `test_keys_resolve`) and `tests/skins/test_boss_poses_l45.gd` (`test_level45_boss_strips_resolve_with_one_frame_per_phase`, plus its `.uid` file).

## Test Results
- `timeout 900 python3 -m unittest tests.assets.test_boss_poses_l45 -v`: **2/2 passed** (0.917s)
  - `test_sizes_and_format`: OK (exact strip dimensions, RGBA 8-bit, transparent corners on all poses, pose 0 vs `HEAD` mean abs diff `0.0000`, later poses visibly distinct with mean abs diff `1.15`–`13.64`, extras copies byte-identical, contact sheet valid)
  - `test_keys_resolve`: OK (`level1_keys.tres` `frame_counts` and `loop_frames`, plus `docs/ASSET_CONTRACT.md` rows)
- `tools/run_tests.sh -gselect=test_boss_poses_l45.gd`: **1/1 passed** (38 asserts, 0.428s)
- `timeout 900 tools/run_tests.sh` (full GUT suite): **939/940 passed, 1 pending** (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu` skipped in headless mode due to unavailable RenderingDevice), 239 scripts, 35,830 asserts, 241.643s, exit code 0.

## What Is Left
- Nothing; all deliverables and acceptance criteria are complete and verified.

## Assumptions
- `assets/boss_poses_l45.py` frames `boss_ink_tyrant` using the base `build_ink_tyrant_geometry()` bounds before adding damage overlays so camera framing, silhouette, and `core_offset` remain locked across all 3 poses.
- Untracked Godot `.import` files and unrelated `.uid` files generated during headless project import were removed so only the assigned deliverables appear in the working tree diff.
