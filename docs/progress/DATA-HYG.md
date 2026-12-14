# DATA-HYG progress

## Done

- **Part (1):** removed the 16 unused stage 2 enemy `ext_resource` lines from
  `data/stages/stage_4.tres`: `turret`, `carrier`, `hatch`, `walker`, `mine`,
  `sniper`, `bomber`, `shieldbearer`, `splitter`, `lancer`, `stalker`,
  `pulsar`, `swarmling`, `hornet`, `orbiter`, `sentinel`. Each was declared
  once and referenced by no wave or typing roster; the tool/script/boss
  resources and every enemy still reached by a wave are kept.
- **Part (2) SKIPPED.** `stage_3.tres`'s raw waves array stays in authored
  order. Existing read-only tests index it by position and compare it to
  `stage_2.tres`:
  - `tests/levels/test_level_3.gd::test_stage_3_waves_name_known_enemies`
    compares `stage.waves[i]` with `STAGE_2.waves[i]` for the stage 2 prefix.
  - `tests/levels/test_level_3.gd::test_stage_3_wave_times_and_counts_match_stage_2_prefix`
    does the same for time/count/interval/formation/y/spacing/snake/mirror/drop.
  - `tests/levels/test_stage_3_hook9.gd` / `test_stage_3_hook10.gd` treat
    `waves[STAGE_2.waves.size() ..]` as the ordered blood stretch.
  Chronological reordering would move the interleaved extra waves into the
  stage 2 prefix slots and break those contract tests, so no wave field or
  array order was changed. `test_stage3_waves_chronological` is marked pending
  with this reason, per the ticket.
- Added `tests/stage/test_stage_data_hygiene.gd` with the named tests:
  - `test_stage4_declares_only_used_enemies` loads `stage_4.tres`, collects
    every enemy referenced by waves and typing rosters, parses the file's
    enemy `ext_resource` paths, loads each, and asserts its id is used.
  - `test_stage3_waves_chronological` pending (part 2 skipped, reason above).
  - `test_stage_spawn_schedule_unchanged` compares the time-sorted
    `(time, enemy id, count)` signature for `stage_3.tres` and `stage_4.tres`
    against hard-coded snapshots taken from the pre-edit data.

## Test results seen

Each command: `timeout 600 tools/run_tests.sh -gselect=<file>.gd`.

| Test file | Result |
|---|---|
| `tests/stage/test_stage_data_hygiene.gd` | 2 passing, 1 pending, 43 asserts |
| `tests/levels/test_stage_data_lint.gd` | 11 passing, 993 asserts |
| `tests/levels/test_level_3.gd` | 8 passing, 755 asserts |
| `tests/levels/test_level_4.gd` | 6 passing, 833 asserts |
| `tests/sim/test_level3_autopilot.gd` | 3 passing, 4 asserts |
| `tests/sim/test_level4_autopilot.gd` | 2 passing, 2 asserts |
| `tests/levels/test_stage_4_hook.gd` | 2 passing, 136 asserts |
| `tests/levels/test_stage_4_sets_de.gd` | 2 passing, 110 asserts |
| `tests/levels/test_stage_4_lanes.gd` | 1 passing, 61 asserts |
| `tests/levels/test_stage_3_hook9.gd` | 3 passing, 30 asserts |
| `tests/levels/test_stage_3_hook10.gd` | 3 passing, 38 asserts |
| `tests/levels/test_levels_4_5_data_lint.gd` | 4 passing, 1349 asserts |
| `tests/stage/test_stage_schedule_audit.gd` | 2 passing, 581 asserts |

Full GUT suite was not run in this sandbox (CI is the full-suite gate).

## Left / assumptions

- Nothing outstanding for this ticket. Part (2) is deliberately skipped and
  documented above.
- The initial Godot import created `.import`/`.uid` artifacts for existing
  files; these were removed so the worktree contains only the assigned files
  plus the new test and its `.uid`.
- `docs/LEVELS.md` was not edited (owned by another ticket).
