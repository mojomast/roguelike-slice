# BAL-3H: Heart of the Vein arteries stop position

## Done

- Applied the BAL-SURVEY fix: in `data/bosses/heart_of_the_vein.tres`,
  subresource `Move_arteries`, `stop_x` changed from `1000.0` to `1060.0`.
  This is the only production/data value changed.
- Ran `tools/balance_report.gd` for `level_3`, seeds 0-7, before and after.
- Added `tests/bosses/test_heart_of_the_vein_probe.gd` pinning the new value.
- Whole suite green, so the value is kept.

## Balance probe: level 3, seeds 0-7 (balance_report.gd)

Runs start with `RunState.START_LIVES = 3`. "Lives left" is 3 minus the
report's "Lives lost".

### Before (`Move_arteries.stop_x = 1000.0`)

| Seed | Won | Ticks | Clear (s) | Lives lost | Lives left | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 9397 | 156.62 | 1 | 2 | 1 | 0 | 2 | 10 |
| 1 | true | 8991 | 149.85 | 0 | 3 | 0 | 0 | 2 | 8 |
| 2 | true | 9426 | 157.10 | 1 | 2 | 1 | 0 | 2 | 10 |
| 3 | true | 9069 | 151.15 | 0 | 3 | 0 | 0 | 2 | 11 |
| 4 | true | 9268 | 154.47 | 1 | 2 | 3 | 2 | 2 | 9 |
| 5 | true | 9007 | 150.12 | 0 | 3 | 0 | 0 | 2 | 9 |
| 6 | true | 10006 | 166.77 | 1 | 2 | 1 | 0 | 2 | 9 |
| 7 | true | 9132 | 152.20 | 1 | 2 | 1 | 0 | 2 | 7 |

- Clear: 8/8. Lives lost total: 5. Lives left mean: 2.375, min: 2.
- Clear time mean: 154.78 s, max: 166.77 s.
- Bosses defeated: 2 on every seed.

### After (`Move_arteries.stop_x = 1060.0`)

| Seed | Won | Ticks | Clear (s) | Lives lost | Lives left | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 8837 | 147.28 | 0 | 3 | 0 | 0 | 2 | 10 |
| 1 | true | 9087 | 151.45 | 0 | 3 | 0 | 0 | 2 | 8 |
| 2 | true | 9797 | 163.28 | 1 | 2 | 1 | 0 | 2 | 10 |
| 3 | true | 8969 | 149.48 | 0 | 3 | 0 | 0 | 2 | 11 |
| 4 | true | 8818 | 146.97 | 0 | 3 | 0 | 0 | 2 | 9 |
| 5 | true | 9014 | 150.23 | 0 | 3 | 0 | 0 | 2 | 9 |
| 6 | true | 8899 | 148.32 | 0 | 3 | 0 | 0 | 2 | 9 |
| 7 | true | 8931 | 148.85 | 1 | 2 | 1 | 0 | 2 | 7 |

- Clear: 8/8. Lives lost total: 2 (was 5). Lives left mean: 2.75 (was 2.375),
  min: 2 (unchanged).
- Clear time mean: 150.73 s (was 154.78 s), max: 163.28 s (was 166.77 s).
- Bosses defeated: 2 on every seed.

Keep criteria met: 8/8 clears, total lives lost dropped 5 -> 2, and all
existing tests stayed green. Value kept at `1060.0`.

## Named test

- `tests/bosses/test_heart_of_the_vein_probe.gd::test_heart_of_the_vein_stop_x_is_pinned`
  loads `heart_of_the_vein.tres` and asserts `phases[1].move.stop_x` is
  `1060.0` (the after-probe value above).

## Test results seen

- Targeted probe:
  `timeout 600 tools/run_tests.sh -gselect=test_heart_of_the_vein_probe.gd`
  -> 1 script, 1/1 tests, 3 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh` -> 264 scripts, 1079 tests,
  1078 passing, 1 pending/risky (`test_neon_storm.gd` skips when
  `RenderingDevice` is unavailable), 40,533 asserts, exit code 0.
- The level 3 sim and autopilot suites run inside the whole suite and pass
  with the new value.

## Left / notes

- Nothing left. Only `data/bosses/heart_of_the_vein.tres` is modified; the
  probe test and its `.uid` are new files.
- Godot's import pass created untracked `*.import` files for pre-existing
  assets and `.uid` files for pre-existing scripts. They are engine artifacts,
  not part of this ticket, and were left untouched and uncommitted (same
  handling as BAL-L3).
- Assumption: "boss clear times" in the spec maps to the report's
  level `Clear (s)` column, which includes the boss fights; the report does
  not break out boss-only timings.
