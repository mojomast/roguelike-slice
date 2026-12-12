# UPG-8: three data-only rule-bender cards

## Done

- Added `data/upgrades/heavy_rounds.tres` (Rare): `damage_mult` 1.2, `fire_rate_mult` 0.9.
- Added `data/upgrades/thrill_seeker.tres` (Uncommon): `rank_rate` 1.25, `score_mult` 1.25.
- Added `data/upgrades/combo_keeper.tres` (Common): `chain_window` +0.6 s (1.2 default -> 1.8 s;
  `chain_window` is additive in `RuleSet.apply`, not a MULTIPLY_KEY).
- Added `tests/upgrades/test_upgrades_b23.gd` with the three contract tests required by the ticket.
- Added three `card_icon_<id>` aliases to `data/art/level1_keys.tres`, immediately after
  `card_icon_scatter_rounds`, reusing existing level-1 card art (`mut_crit`, `mut_score_mult`,
  `mut_time_slow`).
- No code changes and no new rule keys. None of the cards carries the `weapon` tag.

## Test results

- `tools/run_tests.sh -gselect=test_upgrades_b23.gd`: 3/3 tests passed, 45 asserts.
- `tests/player/test_autopilot_v2.gd`: 3/3 tests passed, seeds 0..7 still win.
- `tests/sim/test_run_sim.gd`: 3/3 tests passed, seed-7 weapon draft unchanged.
- Full `tools/run_tests.sh`: 451 tests, 450 passing, 1 pre-existing pending
  (`tests/levels/test_stage_1_b18_hookup.gd` splitter/lancer waves, unrelated to this ticket),
  10752 asserts.

## Assumptions / left

- Reused existing `mut_*` icon art because the ticket permits aliasing an existing image;
  no art was added or modified.
- Nothing left open. No existing tests were edited or weakened.
