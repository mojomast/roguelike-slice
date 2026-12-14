# FEEL-BURN: real enemy burn damage

## Done

- `CombatFeel._tick_enemy_status` now applies the dt-scaled `damage` returned by
  `StatusEffects.tick` to the enemy's `Health` component. `BURN_DPS` remains
  unchanged at 2.0.
- A lethal burn tick calls `GameWorld._kill` once, matching the lethal branch of
  the normal `_on_damage` path. The status entry is then removed. The burn tests
  verify one kill and one `enemy_destroyed` emission, with no repeat on the next
  tick.
- Player status handling is unchanged: burn duration ticks down but never
  damages the ship.
- Added `tests/integration/test_burn_damage.gd` and its Godot UID with exactly
  the three requested tests. They cover damage over time and lethal kill
  routing, expiry, and player immunity.
- Changed only the approved assertion in
  `test_status_burn_slow_and_shock_come_from_live_weapons`; it now expects one
  `BURN_DPS * DT` health reduction after firing stops.

## L1 seed repair

With real burn and the original L1 seed setup, only seed 0 failed: outcome
false, 0 lives, 3 deaths, 148 kills, with Gatekeeper defeated before the final
boss spawned. Both L1 assertions failed from that same run.

I first tried the requested autopilot tuning. Its enemy-body lookahead used the
stage scroll speed for every enemy, while darts and similar enemies move much
faster. Using authored horizontal velocity for linear, sine, homing-y, zigzag,
and scroll movers made L1 seed 0 win with 3 lives and both bosses defeated, and
all eight L1 seeds passed. However, the same change regressed L2's mandatory
boss-defeat test on seeds 5 and 6. I reverted the entire autopilot change rather
than keep a cross-level regression; `src/player/autopilot.gd` has no final diff.

Using the ticket's approved fallback, L1 now adds a documented
`RUN_SEED_OFFSET = 1` when constructing `RunState`, so its eight logical cases
run deterministic seeds 1-8. `SEED_COUNT` remains 8 and every original
assertion, including survival and both boss defeats, is unchanged. This setup
passes all eight L1 runs.

## Targeted test results

Final code/setup unless an attempt is explicitly marked rejected:

- `timeout 600 tools/run_tests.sh -gselect=test_burn_damage.gd`
  - 1 script, 3 tests, 3 passing, 14 asserts, 0.655 s.
- `timeout 600 tools/run_tests.sh -gselect=test_player_feel_wire.gd`
  - 1 script, 11 tests, 11 passing, 69 asserts, 0.915 s.
- Original L1 seed setup, expected reproduction:
  - 1 script, 2 tests, 0 passing; only seed 0 caused both failures.
- Rejected autopilot prediction attempt:
  - L1 passed 2/2, but L2 passed only 1/2 because seeds 5 and 6 lacked the
    required boss defeats. Reverted before the final runs below.
- `timeout 600 tools/run_tests.sh -gselect=test_level1_autopilot.gd`
  - 1 script, 2 tests, 2 passing, 2 asserts, 204.382 s.
- `timeout 600 tools/run_tests.sh -gselect=test_level2_autopilot.gd`
  - 1 script, 2 tests, 2 passing, 2 asserts, 81.283 s.
- `timeout 600 tools/run_tests.sh -gselect=test_level3_autopilot.gd`
  - 1 script, 3 tests, 3 passing, 4 asserts, 111.633 s.
- `timeout 600 tools/run_tests.sh -gselect=test_level4_autopilot.gd`
  - 1 script, 2 tests, 2 passing, 2 asserts, 117.253 s.
- `timeout 600 tools/run_tests.sh -gselect=test_level5_autopilot.gd`
  - 1 script, 2 tests, 2 passing, 2 asserts, 143.8 s.
- `timeout 600 tools/run_tests.sh -gselect=test_autopilot.gd`
  - 1 script, 3 tests, 3 passing, 4 asserts, 0.401 s.
- `timeout 600 tools/run_tests.sh -gselect=test_autopilot_v2.gd`
  - 1 script, 3 tests, 3 passing, 12 asserts, 323.688 s.

## Whole suite

- `timeout 2400 tools/run_tests.sh`
  - 438 scripts, 1839 tests, 1836 passing, 3 risky/pending, 93608 asserts,
    1582.235 s. The command completed successfully with no failing tests.
  - All three pending tests are the existing RenderingDevice-unavailable cases
    in `tests/gpu_fx/test_neon_storm.gd`; no test was skipped or weakened by
    this ticket.

## Left and assumptions

- No gameplay work is left; the named tests and whole suite pass.
- Burn uses the same direct `Health.damage` plus lethal `_kill` sequence as the
  existing hit path. Non-lethal burn intentionally does not manufacture a
  projectile hit or a second source of score.
- Temporary L1 death diagnostics were removed. Import-generated sidecars
  outside the assigned files were removed; only the new burn test UID is kept.
