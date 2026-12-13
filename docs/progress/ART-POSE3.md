# ART-POSE3 Progress Note

## What is done
- Added `assets/level3/build_boss_poses.py` (data-driven `BOSS_SPECS` table, pure Python stdlib, deterministic seeds, idempotent on re-run) that preserves pose 0 byte-for-pixel from each existing Level 3 boss sprite and synthesises progressive blood/flesh damage poses (torn membranes, bleeding wounds, exposed bone ribs, pulsing engorged veins, and weak-point pulse glow) while keeping the exact silhouette, scale, transparent corners, and `core_offset` alignment.
- Generated multi-pose horizontal strips in `assets/level3/` and copied each byte-identical to `assets/level1/extras/`:
  - `boss_clot_colossus.png`: 512x224 (2 poses of 256x224: Spray, Globs)
  - `boss_leech_queen.png`: 576x224 (2 poses of 288x224: Spit, Brood)
  - `boss_plaque_titan.png`: 600x240 (2 poses of 300x240: Shards, Slam)
  - `boss_aneurysm.png`: 560x250 (2 poses of 280x250: Drip, Burst)
  - `boss_heart_of_the_vein.png`: 1056x320 (3 poses of 352x320: Pulse, Arteries, Bleed-out)
- Generated `assets/level3/boss_poses_contact.png` (1088x1434 RGBA 8-bit) displaying every pose across all five bosses.
- Updated `data/art/level1_keys.tres` with alphabetical `frame_counts` (`boss_aneurysm: 2`, `boss_clot_colossus: 2`, `boss_heart_of_the_vein: 3`, `boss_leech_queen: 2`, `boss_plaque_titan: 2`) and `loop_frames` of `1` for the same five keys.
- Updated `docs/ASSET_CONTRACT.md` with strip sizes and pose counts for all five Level 3 bosses.
- Added `tests/assets/test_level3_boss_poses.py` (with `test_sizes_and_format`, `test_keys_resolve`, and module-level `sizes_and_format` / `keys_resolve` aliases) and `tests/skins/test_level3_boss_poses.gd` (with `test_level3_boss_strips_resolve_with_one_frame_per_phase`) plus its Godot-generated `.uid` file.

## Test results
- `timeout 900 python3 -m unittest tests.assets.test_level3_boss_poses -v`: **2/2 passed** in 0.318s (pose 0 MAD vs `git show HEAD` = 0.0000 for all 5 bosses; opaque RGB MAD for damaged poses = 18.96 to 36.50; extras byte-identical; `frame_counts` and `loop_frames` verified; AC aliases `sizes_and_format()` and `keys_resolve()` verified).
- `timeout 600 tools/run_tests.sh -gselect=test_level3_boss_poses.gd`: **1/1 passed** (96 asserts, 0.438s).
- `timeout 900 tools/run_tests.sh` (full GUT suite): **exit 0** — 243 scripts, 959 tests, **958 passed**, 1 pending (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`, RenderingDevice unavailable headless), 36,251 asserts in 183.917s.

## What is left
- Nothing remaining for ART-POSE3.

## Assumptions
- `assets/level3/build_boss_poses.py` reads pose 0 from the existing PNG (or slices `[0:frame_w]` if already a strip), so re-running the script is idempotent and requires no external Python packages.
- `boss_leech_queen`, `boss_plaque_titan`, and `boss_aneurysm` did not yet have rows in `docs/ASSET_CONTRACT.md`, so rows were added alongside the updated `boss_heart_of_the_vein` and `boss_clot_colossus` rows.
- No Godot `.import` files were modified or added.
