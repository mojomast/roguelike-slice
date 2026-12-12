# UPG-10: Transfusion and Blood Rush cards

## Done
- Added `data/upgrades/transfusion.tres` (Uncommon): `shield_hits` +1, `damage_mult` 0.9.
- Added `data/upgrades/blood_rush.tres` (Common): `speed_bonus` +1, `fire_rate_mult` 1.1.
- Both cards are data-only, use existing `RuleSet.DEFAULTS` keys, and carry no tags
  (so they never join the seeded weapon draft).
- Added card icon aliases in `data/art/level1_keys.tres` directly after
  `card_icon_side_winder`: `card_icon_transfusion` -> `mut_second_wind`,
  `card_icon_blood_rush` -> `mut_spin_up`.
- Added `tests/upgrades/test_blood_cards_b32.gd` with the three named contract tests.

## Test results
- `tools/run_tests.sh -gselect=test_blood_cards_b32.gd`: 3/3 passed, 30 asserts.
- `test_autopilot_v2.gd` alone: 3/3 passed, 12 asserts (seeds 0..7 win).
- `test_run_sim.gd` alone: 3/3 passed, 7 asserts (seed-7 weapon draft wins).
- Full suite `tools/run_tests.sh`: 138 scripts, 517 tests, 517 passing, 12516 asserts.

## Notes / assumptions
- Effects chosen from the existing survivability and speed/fire-rate keys only:
  `shield_hits`, `damage_mult`, `speed_bonus`, `fire_rate_mult`.
- No code, rule keys, levels, music, auditions or existing tests were changed.
- Running Godot generated untracked `assets/**/*.import` files in the sandbox; these
  are engine import artifacts and were not authored for this ticket.
