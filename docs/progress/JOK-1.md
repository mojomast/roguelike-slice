# JOK-1: standalone conditional effect engine

## Done

- Added `ConditionalEffect`, a Resource with the five requested triggers, four condition gates, rule deltas, duration, stack cap, and REFRESH/ADD/INDEPENDENT stack modes.
- Added `EffectEngine`, a RefCounted engine with validated registration, event notification, caller-driven ticking and expiration, live-stack inspection, and non-mutating rule application.
- Numeric and multiplier deltas follow `RuleSet`; booleans OR and strings replace. Unknown rule keys reject the definition and are named in the engine's `warnings` list. Unknown input rule keys are left unchanged and also warned.
- Added `tests/upgrades/test_effect_engine.gd` with exactly the five requested test functions. Godot generated the three requested `.uid` files during the import pass.
- No registration, autoload, scene, project, UpgradeDef, RunState, asset, or data edits were made.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_effect_engine.gd`: **5/5 tests passed, 36 asserts**, 1 script, 0.441 seconds. The expected unknown-key warning was printed by the rejection test.
- `timeout 900 tools/run_tests.sh`: **1,147/1,147 runnable tests passed**, 288 scripts, 49,109 asserts, 288.237 seconds. Three pre-existing `tests/gpu_fx/test_neon_storm.gd` checks were pending because RenderingDevice is unavailable; there were no failures. Godot printed existing shutdown ObjectDB/resource warnings after the passing summary.
- The import pass generated unrelated untracked metadata from existing assets and scripts; those generated files were removed afterwards so the remaining changes are only the leased files.

## Assumptions

- Condition context keys are `chain`, `shield_hits`, `lives`, and `hp_ratio`. HP can alternatively be supplied as `hp` and `max_hp`. `below_hp_ratio` is a strict less-than comparison, and a missing value needed by a condition fails that gate.
- REFRESH keeps one stack and resets its timer. ADD shares one refreshed timer across its capped stacks. INDEPENDENT gives each stack its own timer and ignores activations while at the cap.
- A non-positive `duration_s` does not create a live stack. Non-positive `dt` does nothing.
- For `EVERY_N_SECONDS`, `condition["every_n_seconds"]` supplies the positive interval; `tick(dt)` supplies all elapsed time. Other triggers activate through `notify(trigger, ctx)`.
- `active()` returns one dictionary per live stack with `id`, `def`, and `time_left` fields.

## Left

- Nothing in this standalone ticket. A later WIRE ticket must connect game events, context, fixed-step ticking, and compiled rules.
- No existing tests were edited, skipped, or weakened.
