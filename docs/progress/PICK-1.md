# PICK-1: Medal chain

## Done

- Added `MedalChain` (`src/pickups/medal_chain.gd`), a `Resource` helper whose
  exported `values` list defaults to `[100, 200, 500, 1000, 2000, 5000]`.
  `collect()` pays the next value and then advances, clamping on the last value
  so it repeats. `miss()` / `reset()` restart at the first value.
- `PickupField` now spawns medals with id `medal`, sprite key `pickup_medal`
  (gold `tint` fallback until the art lands), chains their points on collection
  and resets the chain when an uncollected medal drifts off-screen.
- Medal points go out on the existing `EventBus.overflow_scored(points, at)`
  signal (the score-pickup/overflow path; `ScoreKeeper` and `EventBus` were not
  edited). `PickupField` also still emits `collected` and
  `EventBus.pickup_collected` as before.
- `DropTable` gained `@export var medal_chance: float = 0.0`. It is an
  independent roll made only when the value is above zero, so tables that leave
  it at the default consume exactly the same RNG and produce the same drops as
  before.

## Tests

- `tests/pickups/test_medals.gd` with exactly the three named tests:
  - `test_medal_value_climbs_when_chained`
  - `test_missing_a_medal_resets_value`
  - `test_drop_tables_without_medals_unchanged`
- Selected run: 1 script, 3 tests, 3 passing, 205 asserts.
- Whole suite: 98 scripts, 370 tests, 370 passing, 8394 asserts
  (`timeout 900 tools/run_tests.sh`, exit 0).

## Notes / assumptions

- Intended sprite key is `pickup_medal` (documented here per the ticket). The
  asset-contract test only scans its own hard-coded/data key lists, so it does
  not fail while the art bee draws the sprite; `SkinnedSprite` draws placeholder
  art for the missing key in the meantime. The gold tint is the fallback.
- `GameWorld` currently reaches `ScoreKeeper.add_overflow` through the power
  receiver's own signal. Wiring `EventBus.overflow_scored` into the run score is
  outside this ticket's files, so medals emit the bus signal and future wiring
  can consume it without touching the pickup.
- The first import pass created untracked `*.import` files for pre-existing
  `assets/` art. They are not part of this ticket and were left untracked.
