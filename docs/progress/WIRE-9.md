# WIRE-9 Progress Note: level 4/5 boss sprite keys

## Done

- Added contract rows for `boss_windup_giant`, `boss_ink_tyrant`,
  `boss_hive_guardian` and `boss_forge_core` in `docs/ASSET_CONTRACT.md`,
  after the existing boss rows and in level/order-of-use order.
- Measured the shipped PNGs exactly:
  - `boss_windup_giant.png`: 280x250, contract 2x size 560x500.
  - `boss_ink_tyrant.png`: 360x320, contract 2x size 720x640.
  - `boss_hive_guardian.png`: 280x250, contract 2x size 560x500.
  - `boss_forge_core.png`: 360x320, contract 2x size 720x640.
- Switched the four `data/bosses/*.tres` hulls from their placeholder keys to
  their own keys. Every `core_sprite_key` remains `boss_core_warden_core`.
- Updated the concrete sprite-key assertions in `test_windup_giant.gd`,
  `test_ink_tyrant.gd` and `test_forge_core.gd`. `test_hive_guardian.gd` only
  asserted that the key was non-empty, so it did not need an edit.
- Left boss sizes and hitboxes unchanged. The level art sets fit sprites into
  the `BossDef.size`, so the PNG pixel dimensions are source resolution rather
  than collision dimensions. Aspect differences are small for Windup Giant,
  Ink Tyrant and Hive Guardian (about 2.0-2.3%). Forge Core's round, margined
  art is about 7.1% wider in data than the source aspect; that is not a clear
  hitbox disagreement, and the existing boss tests pin the current gameplay
  size.

## Test results

Targeted runs after the change:

- `timeout 600 tools/run_tests.sh -gselect=test_asset_contract.gd`:
  4/4 tests passed, 351 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_level_one_art.gd`:
  16/16 tests passed, 413 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_windup_giant.gd`:
  3/3 tests passed, 61 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_ink_tyrant.gd`:
  3/3 tests passed, 84 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_hive_guardian.gd`:
  3/3 tests passed, 51 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_forge_core.gd`:
  3/3 tests passed, 83 asserts.

Whole suite:

- First `timeout 900 tools/run_tests.sh`: 216 scripts, 819 tests, 816 passing,
  2 failing, 1 pending, 19642/19647 asserts. Both failures were my test-runner
  mistake, not a data/code failure: I removed generated `.import` cache files
  while the suite was still running, so `test_level_one_art.gd` and
  `test_track_streamer.gd` could not resolve background PNGs during that run.
- Re-ran the import-producing targeted level-art test (16/16 passed), then
  re-ran `timeout 900 tools/run_tests.sh`: **216 scripts, 819 tests, 818
  passing, 0 failing, 1 pending, 19647 asserts, exit code 0**. The pending test
  is the pre-existing headless `RenderingDevice is not available` case in
  `tests/gpu_fx/test_neon_storm.gd`.

## Left

- None for WIRE-9.

## Assumptions / notes

- Pillow is not installed in the sandbox (`ModuleNotFoundError` for `PIL`), so
  the exact dimensions were read from the PNG IHDR headers with the Python
  standard library and cross-checked by opening the images.
- The contract's logical size columns use the shipped sprites' exact 1x pixel
  dimensions, with the 2x column doubled, matching the art workers' 1x/2x
  contact-sheet convention and the existing contract format.
- The old placeholder comment adjacent to the Ink Tyrant assertion was left
  untouched because the ticket said to edit nothing else in those tests; only
  the assertion itself now expects `boss_ink_tyrant`.
- Godot's import pass generated untracked `.import` and `.uid` cache files for
  pre-existing assets/scripts. Since WIRE-9 adds no new `.gd` files and those
  files are outside the lease, they were removed after the passing suite; the
  test script regenerates needed imports on each run.
- Godot printed its usual shutdown resource-leak warnings on the full suite,
  but the suite exit code was 0.
