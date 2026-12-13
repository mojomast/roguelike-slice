# DROP-1: LootRoller

## Done

- Added `src/pickups/loot_roller.gd` (`class_name LootRoller`, `extends RefCounted`):
  weighted loot selection from `{id, weight, rarity}` entries using a caller-supplied
  `RandomNumberGenerator`.
  - `roll() -> String`; empty table or all-zero weights returns `""`.
  - `roll_many(n) -> Array[String]`.
  - Pity: after `PITY_THRESHOLD` consecutive rolls whose result rarity is not in
    `PITY_RARITIES` the next roll is forced to the heaviest positive-weight entry of
    a pity rarity, then the counter resets.
  - `weight_scale(rarity, mult)` sets a per-rarity weight multiplier (<= 0 makes the
    rarity unpickable).
  - Entries with effective weight <= 0 are never picked, including by pity.
- Added `tests/pickups/test_loot_roller.gd` with exactly the four named tests.
- `DropTable` and every existing file were left untouched. No wiring done (WIRE
  ticket owns that).

## Test results

Named file, `timeout 600 tools/run_tests.sh -gselect=test_loot_roller.gd`:

- Tests: 4, Passing: 4, Asserts: 115, Time ~0.45 s.

Whole suite, `timeout 900 tools/run_tests.sh`:

- Exit code 0.
- Scripts: 288, Tests: 1149, Passing: 1146, Risky/Pending: 3, Asserts: 49188.
- The 3 pending tests are the pre-existing `tests/gpu_fx/test_neon_storm.gd` cases
  that need a RenderingDevice (headless sandbox has none); they are unrelated to
  DROP-1 and were pending before this change.

## Assumptions

- Rarity names are plain strings owned by the caller; the default pity rarity is
  `"rare"` (`PITY_RARITIES`), threshold 20 (`PITY_THRESHOLD`).
- `weight_scale` replaces the multiplier for a rarity (default 1.0) rather than
  compounding it.
- `pity_threshold` and `pity_rarities` are per-instance overridable copies of the
  constants so callers/tests can tune the guarantee without rewriting entries.
- `test_weights_respected_over_many_rolls` clears `pity_rarities` so it measures pure
  weights; tolerance is 0.03 absolute proportion at 4000 seeded rolls.
- Ties for the heaviest pity entry keep the earliest entry, keeping forced picks
  deterministic.

## Left

- Wiring into gameplay/drop tables is explicitly out of scope (later WIRE ticket).
