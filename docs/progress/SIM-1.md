# SIM-1: headless balance report

## Done

- Added `tools/balance_report.gd`, a read-only `SceneTree` report that accepts
  `--level=<number|level_id>` and inclusive seed ranges (`--seeds=0-7`), comma
  lists (`--seeds=0,2,5`), or one seed.
- The report resolves levels through `LevelLibrary`, exits with status 2 for an
  unknown level or invalid arguments, and writes no files under `res://`.
- Each seed runs the existing `GameWorld`, `RunState`, classic power bar and
  `Autopilot` at a fixed 1/60 s step with the selected level's stage and track.
- Rows report seed, win state, ticks, clear seconds, lives lost, damage taken,
  shield losses, bosses defeated and peak live on-screen enemies. The summary
  reports win rate plus mean and maximum clear time for winning rows.
- Added exactly the four requested pure-function tests in
  `tests/tools/test_balance_report.gd`. No full simulation runs in that file.
- No gameplay or balance data was changed or tuned.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_balance_report.gd`
  - 1 script, 4/4 tests passed, 15 assertions, 0.565 s.
  - Passed: `test_parse_args_level_and_seed_range`,
    `test_parse_args_seed_list`, `test_summary_maths`, and
    `test_unknown_level_is_rejected`.
- `timeout 900 tools/run_tests.sh`
  - 201 scripts, 771/771 tests passed, 17,403 assertions, 155.184 s.
- `timeout 600 tools/run_tests.sh -gselect=test_level3_autopilot.gd`
  - 3/3 tests passed, 4 assertions, 54.795 s.
- A direct `--level=999 --seeds=0` invocation was also checked and returned a
  non-zero exit status with `unknown level: level_999`.

Godot emitted shutdown cleanup warnings: 9 ObjectDB instances after each
standalone level-3 report, 9 after the isolated level-3 GUT run, and 8 resources
after the full suite. The report and test commands otherwise exited successfully;
there were no script errors or test failures in the final runs.

## Level 3 balance report

Each seed was run once in its own command, with this exact command form and the
shown seed substituted from 0 through 7:

```sh
timeout 170 godot --headless --path . -s tools/balance_report.gd -- --level=3 --seeds=0
timeout 170 godot --headless --path . -s tools/balance_report.gd -- --level=3 --seeds=1
timeout 170 godot --headless --path . -s tools/balance_report.gd -- --level=3 --seeds=2
timeout 170 godot --headless --path . -s tools/balance_report.gd -- --level=3 --seeds=3
timeout 170 godot --headless --path . -s tools/balance_report.gd -- --level=3 --seeds=4
timeout 170 godot --headless --path . -s tools/balance_report.gd -- --level=3 --seeds=5
timeout 170 godot --headless --path . -s tools/balance_report.gd -- --level=3 --seeds=6
timeout 170 godot --headless --path . -s tools/balance_report.gd -- --level=3 --seeds=7
```

| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 8092 | 134.87 | 1 | 1 | 0 | 2 | 19 |
| 1 | true | 8898 | 148.30 | 1 | 1 | 0 | 2 | 22 |
| 2 | true | 8323 | 138.72 | 1 | 1 | 0 | 2 | 23 |
| 3 | true | 8281 | 138.02 | 1 | 1 | 0 | 2 | 20 |
| 4 | true | 9470 | 157.83 | 1 | 1 | 0 | 2 | 12 |
| 5 | true | 8228 | 137.13 | 1 | 1 | 0 | 2 | 16 |
| 6 | true | 8438 | 140.63 | 1 | 1 | 0 | 2 | 22 |
| 7 | true | 8046 | 134.10 | 1 | 1 | 0 | 2 | 12 |

Combined summary: 8 runs, 8 wins, 100.00% win rate, mean clear time 8,472 ticks
(141.20 s), maximum clear time 9,470 ticks (157.83 s).

## Assumptions and metric definitions

- `--level=3` is shorthand for `level_3`; full ids such as `--level=level_3`
  are accepted too.
- Ticks are `GameWorld.tick_count` when `sector_finished` fires, matching the
  existing level-3 autopilot test; seconds are ticks divided by 60. This includes
  the world's normal clear/game-over delay.
- `won` is the sector's `sector_finished(true)` result. Boss defeats are counted
  separately from `EventBus.boss_defeated`, so a boss timeout clear remains
  distinguishable from an actual boss kill.
- Damage taken is the count of player deaths plus absorbed shield hits; the
  current simulation does not expose a separate numerical player-HP damage total.
  Shield lost is the `EventBus.shield_hit` count.
- Lives lost is starting lives minus ending lives. Peak enemies counts live
  entities inside `WorldContext.on_screen` after each fixed step.
- Mean and maximum clear times include winning rows only; they are zero when no
  row wins.

## Development issue and resolution

The first direct CLI attempt compiled before the project's autoloads were
available, so gameplay scripts could not resolve `EventBus` or `VFX`. The tool now
defers startup until the tree is initialized and loads gameplay scripts at runtime.
The four pure tests and all eight final standalone reports passed after that fix.

## Left

Nothing for SIM-1. Applying this report to balance levels 4 and 5 is future work;
no level data was tuned here.
