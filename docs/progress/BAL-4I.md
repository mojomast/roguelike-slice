# BAL-4I: Ink Tyrant Brush Burst hover probe

## Change

- In `data/bosses/ink_tyrant.tres`, only the Brush Burst `Move_brush.stop_x`
  changed: **1000.0 -> 1060.0**. Ink Wash (1010.0) and Overpaint (985.0) are
  untouched, as are HP, phases, patterns and timings.
- This pins the second-phase hover a little farther from the player instead of
  letting the Brush Burst contact/reset loop cost lives.
- Added `tests/bosses/test_ink_tyrant_probe.gd::test_ink_tyrant_stop_x_is_pinned`
  to lock the accepted value and cite the table below.

## Balance measurements

Command for both reports:

`timeout 900 godot --headless --path . -s tools/balance_report.gd -- --level=4 --seeds=0-7`

The balance report measures the whole level (mid-boss, typing and Ink Tyrant).
Boss clear times below are the Ink Tyrant `boss_spawned` -> `boss_defeated` gap
from an ad-hoc headless probe of the same seeds; the spawn tick is 11,454 on
every run.

### Before (stop_x = 1000.0)

| Seed | Won | Ticks | Clear (s) | Lives lost | Lives left | Damage taken | Shield lost | Bosses defeated | Boss fight (s) |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 13648 | 227.47 | 1 | 2 | 1 | 0 | 2 | 33.97 |
| 1 | true | 12186 | 203.10 | 0 | 3 | 0 | 0 | 2 | 9.60 |
| 2 | true | 12189 | 203.15 | 0 | 3 | 0 | 0 | 2 | 9.65 |
| 3 | true | 12197 | 203.28 | 0 | 3 | 0 | 0 | 2 | 9.78 |
| 4 | true | 13553 | 225.88 | 1 | 2 | 4 | 3 | 2 | 32.38 |
| 5 | true | 12197 | 203.28 | 0 | 3 | 0 | 0 | 2 | 9.78 |
| 6 | true | 12182 | 203.03 | 0 | 3 | 0 | 0 | 2 | 9.53 |
| 7 | true | 13455 | 224.25 | 1 | 2 | 1 | 0 | 2 | 30.75 |

- Clears: **8/8**; total lives lost: **3**; lives left mean **2.625**, min **2**.
- Whole-level clear mean **211.68 s**, max **227.47 s**.
- Ink Tyrant fight mean **18.18 s**, max **33.97 s** (three 30-34 s fights).

### After (stop_x = 1060.0)

| Seed | Won | Ticks | Clear (s) | Lives lost | Lives left | Damage taken | Shield lost | Bosses defeated | Boss fight (s) |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 12591 | 209.85 | 0 | 3 | 0 | 0 | 2 | 16.35 |
| 1 | true | 12308 | 205.13 | 0 | 3 | 0 | 0 | 2 | 11.63 |
| 2 | true | 12307 | 205.12 | 0 | 3 | 0 | 0 | 2 | 11.62 |
| 3 | true | 12317 | 205.28 | 0 | 3 | 0 | 0 | 2 | 11.78 |
| 4 | true | 12456 | 207.60 | 0 | 3 | 0 | 0 | 2 | 14.10 |
| 5 | true | 12305 | 205.08 | 0 | 3 | 0 | 0 | 2 | 11.58 |
| 6 | true | 12209 | 203.48 | 0 | 3 | 0 | 0 | 2 | 9.98 |
| 7 | true | 12987 | 216.45 | 1 | 2 | 1 | 0 | 2 | 22.95 |

- Clears: **8/8**; total lives lost: **1**; lives left mean **2.875**, min **2**.
- Whole-level clear mean **207.25 s**, max **216.45 s**.
- Ink Tyrant fight mean **13.75 s**, max **22.95 s**.

The after run keeps 8/8 clears, cuts total lives lost 3 -> 1 and shortens every
long Brush Burst fight, so the change is kept.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_ink_tyrant_probe.gd`:
  **1 script, 1 test, 3 assertions; all passed** (0.446 s).
- `timeout 900 tools/run_tests.sh`: **264 scripts, 1,079 tests, 1,078 passing,
  1 pending, 40,533 assertions; no failures** (241.643 s, exit 0). The pending
  test is the existing `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
  (RenderingDevice unavailable headless).
- The run included `tests/player/test_autopilot_v2.gd` seeds 0-7,
  `tests/sim/test_run_sim.gd`, `tests/sim/test_level*_autopilot.gd`, the typing
  sims, and the Ink Tyrant/boss data tests, all green.

## Left / assumptions

- No remaining work or known issues.
- Boss clear times come from a throwaway headless probe that timed the Ink
  Tyrant `boss_spawned`/`boss_defeated` events; no harness file was added to the
  repo, only the pinned value and its test.
- Only the four assigned paths are changed: the boss resource, the new probe
  test plus its `.uid`, and this note. Godot's first import generated untracked
  `.import`/`.uid` artifacts; they were removed so the diff stays inside the
  lease.
