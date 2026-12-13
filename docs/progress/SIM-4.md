# SIM-4: per-boss duel guard

## Done

- Added `tests/sim/test_boss_duels.gd` and its Godot UID.
- Added one named duel test for each of the nine bosses referenced by the five
  shipped levels: Clot Colossus, Core Warden, Dreadnought, Forge Core,
  Gatekeeper, Heart of the Vein, Hive Guardian, Ink Tyrant and Windup Giant.
- Added `test_every_level_boss_has_a_duel_test`, which derives the expected set
  from each level stage's `boss`, `mid_boss` and `extra_mid_bosses` and compares
  it with the duel registry.
- Each duel uses a fresh seed-5 `RunState`, the classic power bar and an
  `Autopilot` in a minimal `GameWorld`. The stage has no waves or track, and only
  the requested boss is spawned.
- The mid-run fixture advances to sector 2 through the same seeded draft and
  autopilot-pick path used by `tests/helpers/run_sim.gd`. Seed 5 selects
  `rail_driver` and `sticky_cursor`. Six normal capsule/activation purchases
  provide SPEED 2, MISSILE 1, LASER 1 and OPTION 2 before the duel.
- Every duel asserts an actual boss-defeat event, a win, no escape, at most two
  player deaths, and defeat before both the derived budget and the world's
  75-second boss limit.
- The budget formula is
  `900 + 3 * ceil(boss.hp) + 480 * boss.phases.size()` ticks: 15 base seconds,
  0.05 seconds per HP and 8 seconds per phase.

## Final observed duels

All rows used seed 5, ended in a win and emitted no boss-escape event.

| Boss | Defeat tick | Budget | Player deaths |
|---|---:|---:|---:|
| clot_colossus | 141 | 2190 | 0 |
| core_warden | 421 | 3300 | 0 |
| dreadnought | 1576 | 3492 | 0 |
| forge_core | 680 | 3480 | 1 |
| gatekeeper | 421 | 2670 | 0 |
| heart_of_the_vein | 818 | 3480 | 1 |
| hive_guardian | 456 | 2190 | 0 |
| ink_tyrant | 725 | 3480 | 1 |
| windup_giant | 141 | 2190 | 0 |

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_boss_duels.gd`: passed, 10/10
  tests and 56 assertions in 2.735 seconds.
- `timeout 900 tools/run_tests.sh`: passed, 1133 passing tests, 3 pending tests
  because RenderingDevice is unavailable, and 44,824 assertions in 266.476
  seconds. The command exited successfully. After the passing summary Godot
  printed ObjectDB/resource leak warnings during engine shutdown; the focused
  duel run did not print those warnings.

## Earlier failure and resolution

The first fixture had the two drafted upgrades but an empty power bar. Five
tests failed: Core Warden (defeat tick 4271), Dreadnought (3908), Gatekeeper
(2781) and Hive Guardian (3691) missed their initial budgets. Heart of the Vein
escaped at the 4500-tick world limit with 34.185 HP remaining, in phase 2 and
mode 1; its run ended at tick 4657 with zero player deaths. Adding the normal
mid-run power-bar purchases resolved all five failures without changing
production code or data. No boss remains excluded.

## Assumptions and remaining work

- Mid-bosses are spawned through `_spawn_boss` in their isolated duels so the
  world's boss time limit and sector-finish path apply to every boss equally.
- Track resources contain arena timing rather than additional boss references;
  the stage fields above are therefore the complete boss coverage source.
- The six power-bar purchases are a conservative later-sector loadout and use
  only the normal `PowerUpReceiver` APIs.
- No production code or content was changed. No duel assertions were omitted.
- Nothing remains for SIM-4.
