# WAVE-1: WaveComposer

## Done
- `src/stage/wave_composer.gd`: `class_name WaveComposer extends RefCounted`, a
  standalone procedural wave generator. No stage `.tres` reads, no Node tree.
- Budget: `BASE_BUDGET = 16.0`, `BUDGET_GROWTH = 4.0` per wave index, exposed
  through `budget_for(wave_index, params)`. `params` may override
  `base_budget`, `budget_growth`, `max_per_wave`, `start_delay` and `formation`.
- `compose(seed, wave_index, enemy_pool, params)` fills a wave by spending the
  budget on pool entries (`{id, cost, tags}`), purely budget-driven. Tags are
  never required, so an anti-armor enemy is optional.
- Caps: `MAX_PER_WAVE = 24` entries (a smaller `max_per_wave` param also wins).
- `FORMATIONS = ["line", "vee", "column", "pincer"]`; each result entry is
  `{enemy_id, spawn_time, lane (0..1), formation}`. Lanes and spawn intervals
  are per-formation consts.
- Determinism: RNG is `SeededRng.derive(seed, "wave_composer:<wave_index>")`, so
  the same seed and index replay identically. No global RNG or time calls.
- `tests/stage/test_wave_composer.gd`: the four named tests
  `test_budget_is_respected`, `test_same_seed_same_waves`,
  `test_difficulty_scales_with_index`, `test_empty_pool_returns_empty`.

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_wave_composer.gd`:
  4/4 tests passing, 502 asserts, 0.44 s.
- `timeout 900 tools/run_tests.sh` (whole suite): 288 scripts, 1149 tests,
  1146 passing, 0 failures (junit `failures="0"`), 49575 asserts, 328.6 s.
  The 3 pending tests are the existing headless GPU checks in
  `tests/gpu_fx/test_neon_storm.gd` (`RenderingDevice` unavailable).

## What is left
- Wiring into a mode is a later WIRE ticket; this module is intentionally not
  registered, autoloaded or referenced by any existing scene.

## Assumptions
- Pool costs are per spawned enemy and positive; zero-cost entries are allowed
  but bounded by the entry cap, negative costs and empty ids are skipped.
- `params` is optional but typed as required by the spec; passing `{}` uses all
  const defaults.
- The budget is a float; one `COST_EPSILON` (0.0001) of slack avoids float
  rounding rejecting an exact-budget entry, and tests allow 0.001.
- Spawn times start at `START_DELAY` and step by the formation interval; no
  wave duration is implied by this module.
- No existing files were edited; work is uncommitted for the launcher.
