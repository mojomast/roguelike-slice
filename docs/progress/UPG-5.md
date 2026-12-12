# UPG-5: Second Wind

## Done

- Added `shield_regen_time` to `RuleSet.DEFAULTS` (float, default `0.0` = off).
- `PlayerController` tracks a quiet streak and restores one shield hit after
  `shield_regen_time` seconds without a hit, repeating until the compiled
  `shield_hits` cap. Hits, shield activation and death restart/clear the streak.
  With the default `0.0` the classic shield path is unchanged.
- Added `data/upgrades/second_wind.tres` (Uncommon, no `weapon` tag):
  `shield_regen_time = 9.0`, `score_mult = 0.9`.
- Added `card_icon_second_wind` alias in `data/art/level1_keys.tres`, directly
  after `card_icon_extra_ship`, reusing `mut_shield_regen`.
- Added `tests/upgrades/test_second_wind.gd` with the three contract tests.

## Tests run

- `timeout 600 tools/run_tests.sh -gselect=test_second_wind.gd`
  - 1 script, 3 tests, 3 passing, 10 asserts.
- `timeout 900 tools/run_tests.sh`
  - 98 scripts, 370 tests, 370 passing, 8206 asserts.

## Assumptions

- Regeneration only applies while a shield is actually up (`shield_hp > 0`).
  A hit that breaks the last shield hit still removes the shield entirely
  (power bar shield level resets as in classic play), so Second Wind does not
  revive a broken shield from zero. This keeps the shield view and power-bar
  level in sync.
- A regenerated hit restarts the full quiet timer; it does not bank leftover
  time beyond the interval.
- Default `0.0` makes `_update_shield_regen` a no-op, so behaviour is unchanged
  without the card.

## Left

Nothing. All named tests and the whole suite pass.
