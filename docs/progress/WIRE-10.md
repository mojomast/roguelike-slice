# WIRE-10 progress

## Done

- Added three `boss_backgrounds` sub-resources (`Resource_boss_far`, `Resource_boss_mid`, `Resource_boss_near`) to `data/levels/level_4.tres` and `data/levels/level_5.tres`.
- Both levels use the existing mapped keys `bg_l1b_far`, `bg_l1b_mid` and `bg_l1b_near`, with placeholders `bg_layer_0..2` and speeds 6/22/54 px/s. Those speeds are lower than the matching track-layer scroll speeds at the stage scroll speed of 95 px/s.
- Wrote `tests/levels/test_boss_backdrops_l45.gd` with exactly the ticket's three named tests. Besides the required count and key-distinctness checks, the tests confirm that the keys resolve to each level's own `assets/level<N>/boss_bg/{far,mid,near}.png` and that the boss layers scroll slower than the matching track layers.
- No edit to `data/art/level1_keys.tres` or `docs/ASSET_CONTRACT.md` was needed: the existing key map already aliases `bg_l1b_far/mid/near` to `far/mid/near`, the contract already documents those keys, and each art set's recursive first-folder scan resolves those file names from the level's own `boss_bg` folder before the track folders.

## Test results observed

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_boss_backdrops_l45.gd`
  - 1 script, 3 tests, 3 passing, 104 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 223 scripts, 839 tests, 838 passing, 1 risky/pending (`test_impulse_semantics_match_cpu`, pending because RenderingDevice is unavailable), 21,643 asserts.
  - Command exit code 0.
  - The new file appeared in the suite as `res://tests/levels/test_boss_backdrops_l45.gd`, 3/3 passed.

## Left / assumptions

- Nothing is left for WIRE-10.
- Assumption: reusing the level-3 boss backdrop keys is intentional because they are generic aliases to `far.png`, `mid.png` and `near.png`; the active level art set determines which level's folder supplies the files.
- The one pending whole-suite test is pre-existing infrastructure fallout from the headless/no-RenderingDevice environment, not a WIRE-10 failure.
