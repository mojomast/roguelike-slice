# RUN-5: Bomb drops from carriers and spinners

## Done

- `data/enemies/carrier.tres`: the existing `DropTable` now lists
  `&"capsule"` and `&"bomb"` with weights `[1.0, 0.12]`. `chance` stays 1.0;
  no other field changed.
- `data/enemies/spinner.tres`: same two pickups and weights on its existing
  `DropTable`. Its `chance` stays 1.0; the table previously relied on the
  default capsule pickup and now declares the pair explicitly.
- No other enemy, table, wave, autopilot or simulation data was changed.
- Added `tests/run/test_bomb_drops.gd` with exactly the named tests:
  - `test_carrier_can_drop_a_bomb`
  - `test_spinner_can_drop_a_bomb`
  - `test_bomb_is_a_rare_drop`
  Each test loads the real `.tres` and rolls the real `DropTable`; the rarity
  test checks bomb weight is positive, below the capsule weight, and under a
  quarter of the table total.

## Test results

- Named tests: `timeout 600 tools/run_tests.sh -gselect=test_bomb_drops.gd`
  - 1 script, 3 tests, 3 passing, 18 asserts, exit 0.
- Autopilot and run-sim guards:
  `godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=
  -gtest=res://tests/player/test_autopilot_v2.gd,res://tests/sim/test_run_sim.gd -gexit`
  - 2 scripts, 6 tests, 6 passing, 19 asserts, exit 0.
  All seeds 0..7 still win and the seed-7 weapon-draft run still wins.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 119 scripts, 433 tests, 430 passing, 3 pending, 10396 asserts, exit 0.
  The 3 pending tests are pre-existing and documented in HOOK-3, HOOK-5A and
  HOOK-5B; none are in this ticket's files.

## Left / assumptions

- Nothing left for RUN-5.
- Bomb drop weight is 0.12 against capsule 1.0, so roughly 10.7% of these
  enemies' drops are bombs while the overall drop chance is unchanged.
- The import pass leaves untracked `assets/**/*.import` files outside this
  ticket's lease; like the PICK-2 note, they were left untracked. The new
  `tests/run/test_bomb_drops.gd.uid` is kept for the diff.
