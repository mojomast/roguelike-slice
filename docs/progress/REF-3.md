# REF-3: Split WeaponSystem firing

## Done

- Added `src/weapons/weapon_system_fire.gd`, a `RefCounted` static helper that now
  owns projectile/pattern emission, missile launch setup, ripple construction,
  beam ticking and probing, rail fire, and chain lightning fire.
- Kept weapon selection, cooldowns, charge state, spin-up, ripple lifetime and
  damage, fusion hooks, public fields, and public methods in `WeaponSystem`.
  `_fire()` and `_tick_beam()` delegate to the helper without changing call order.
- Reduced `src/weapons/weapon_system.gd` from 427 to 278 lines: 149 lines removed,
  a 34.9% reduction.
- Added four direct helper tests in `tests/weapons/test_weapon_system_split.gd`:
  projectile volleys and option headings, rail penetration, ripple construction
  and damage scaling, and first-hit beam damage.
- No other source file or existing test was edited.

## Verification

- `godot --headless --path . --import`: passed before the test runs.
- Baseline `timeout 900 tools/run_tests.sh`: 177 scripts, 693/693 tests, 15,749
  assertions.
- `timeout 170 tools/run_tests.sh -gselect=test_weapon_system.gd`: 5/5 tests,
  9 assertions.
- `timeout 170 tools/run_tests.sh -gselect=test_weapon_system_split.gd`: 4/4
  tests, 19 assertions.
- Final `timeout 900 tools/run_tests.sh`: 178 scripts, 697/697 tests, 15,768
  assertions.
- `timeout 170 tools/run_tests.sh -gselect=test_autopilot_v2.gd`: 3/3 tests, 12
  assertions. Seeds 0-7 all win and the repeated seed-7 score, kill, and tick
  counts remain identical.
- `timeout 170 tools/run_tests.sh -gselect=test_run_sim.gd`: 3/3 tests, 7
  assertions. Same-seed sector results and the full seed-7 win pass.

## Remaining work and failures

None. The pre-existing Godot shutdown warnings about leaked objects/resources
appeared in both baseline and final full-suite runs; both runs exited successfully
with every test passing.

## Token usage

Approximately 100k tokens including tool output; exact accounting is not exposed
by this runtime.
