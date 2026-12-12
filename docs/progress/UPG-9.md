# UPG-9: three data-only rule-bender cards

## Done

- Added `data/upgrades/blood_pact.tres` (Rare): `damage_mult` 1.25, `shield_hits` -1.
- Added `data/upgrades/second_skin.tres` (Uncommon): `shield_regen_time` 12.0 seconds.
- Added `data/upgrades/magnet_core.tres` (Common): `capsule_magnet` +90.0 pixels.
- Added `tests/upgrades/test_upgrades_b26.gd` with exactly the three contract tests required by the ticket;
  Godot generated `tests/upgrades/test_upgrades_b26.gd.uid` during the import pass.
- Added three `card_icon_<id>` aliases to `data/art/level1_keys.tres`, immediately after
  `card_icon_combo_keeper`, reusing `mut_glass_cannon`, `mut_shield_regen`, and `mut_magnet`.
- No code changes and no new rule keys. None of the cards carries the `weapon` tag.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_upgrades_b26.gd`: 3/3 tests passed, 42 asserts.
- `tests/player/test_autopilot_v2.gd`: 3/3 tests passed, 12 asserts; seeds 0..7 still win.
- `tests/sim/test_run_sim.gd`: 3/3 tests passed, 7 asserts; the seed-7 weapon-draft run still wins.
- `timeout 900 tools/run_tests.sh`: 146 scripts, 545/545 tests passed, 13068 asserts in 73.52 seconds.
  Godot printed ObjectDB/resource shutdown warnings after the passing summary; the runner exited successfully.

## Assumptions / left

- Reused existing `mut_*` icon art as permitted; no art assets were added or modified.
- Used the specified values without balance changes because all required seeded runs passed on the first iteration.
- Nothing left open. No existing tests were edited, skipped, or weakened.
