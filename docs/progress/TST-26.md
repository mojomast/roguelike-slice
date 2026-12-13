# TST-26 — Core coverage pass B

Status: done. Test-only change; no production code, data or assets touched.

## What is done

Added `tests/core/test_core_coverage_b.gd` (plus its Godot-generated `.uid`)
with 23 tests: one `test_coverage_file_loads_and_runs` sanity test and 22
focused, current-behaviour tests across six headless-safe core helpers.

Scripts covered (2-4 tests each):

| Script | Tests | Behaviours asserted |
|---|---|---|
| `src/core/cli_args.gd` (`CliArgs`) | 4 | option defaults, pressure clamping both ends, `--typepew`/`--skip-intro`/negative seed, unknown flags ignored |
| `src/core/score_keeper.gd` (`ScoreKeeper`) | 4 | graze pays `GRAZE_POINTS * n * score_mult` without chaining, cancel scales by the live chain multiplier, overflow pays without chaining, `score_changed` signal payload via `watch_signals` |
| `src/core/resource_directory.gd` (`ResourceDirectory`) | 3 | missing dir indexes to empty, `load_all` returns filename-sorted resources, index size/id matches loaded weapons |
| `src/core/run_options.gd` (`RunOptions`) | 4 | constructor clamps pressure and leaves defaults, typing wins over daily, `pretty_date` edges, `conditions`/`score_factor` clamp |
| `src/core/run_flow_helpers.gd` (`RunFlowHelpers`) | 4 | `valid_start_level` accept/reject, seed precedence (requested > CLI), daily date seed, `copy_upgrade_defs_from` filters and clears |
| `src/core/run_controller.gd` (static helpers) | 3 | `rules_with_modifier` delegate does not mutate base, `autoplay_pick_route` first/null, `random_seed` bounded to 0..999999 |

## Test results (what I saw)

- Named file: `timeout 600 tools/run_tests.sh -gselect=test_core_coverage_b.gd`
  → **23/23 passing, 74 asserts, 0 failing**.
- Whole suite: `timeout 900 tools/run_tests.sh`
  → **279 scripts, 1149 tests, 1146 passing, 3 pending/risky, 0 failing,
  44842 asserts**. The 3 pending tests are the pre-existing
  `tests/gpu_fx/test_neon_storm.gd` RenderingDevice checks (headless has no
  GPU), unrelated to this ticket.

## Covered vs skipped

Covered: `cli_args.gd`, `score_keeper.gd`, `resource_directory.gd`,
`run_options.gd`, `run_flow_helpers.gd`, and the pure static helpers on
`run_controller.gd`.

Skipped (and why):
- `event_bus.gd` — autoload signal bus, already exercised by nearly every suite.
- `game_world.gd` — fixed-step orchestrator needing the full node/scene tree and
  physics; covered by the sim/stage suites.
- `run_state.gd` — already covered by `test_run_state.gd`, `test_sector_map.gd`,
  `test_pressure.gd`.
- `profile.gd` / `seeded_rng.gd` / `input_setup.gd` — already have dedicated
  core tests (`test_profile.gd`, `test_seeded_rng.gd`, `test_input_setup.gd`).
- `settings.gd` — persistence and audio-bus side effects; already covered by
  typing/vfx settings tests, and writing a temp ConfigFile here adds no new
  pure behaviour.
- `palette.gd` — static global palette state; mutating it in a test can leak
  into other suites, so it was left to the level tests that own that global.
- `main.tscn` — scene, not a script.

## Assumptions / notes

- Behaviour was asserted as-is; no production bug was found that required
  dropping an assertion.
- `RunFlowHelpers.valid_start_level("no_such_level")` intentionally logs a
  `push_warning`; that is current behaviour and does not fail the test.
- Signal payloads are read with GUT's `get_signal_parameters`, which returns the
  latest emission's flat argument array (not a per-emission list).
- The test harness' import pass created untracked `.import`/`.uid` artifacts for
  pre-existing assets; these were cleaned up so the working tree contains only
  the assigned deliverable files.
