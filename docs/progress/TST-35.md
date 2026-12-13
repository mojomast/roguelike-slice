# TST-35 - level data lint

## Done
- Added `tests/data/test_level_data_lint.gd` (+ Godot-generated `.uid`) with
  exactly the named tests:
  - `test_every_level_def_loads_and_names_its_stages`
  - `test_every_level_stage_music_and_boss_resolve`
  - `test_stage_waves_are_time_ordered`
- Read-only lint: it only loads shipped `.tres` files and asserts. No `data/`,
  `assets/`, scene, autoload or `project.godot` changes.

## Results
- Targeted run (`tools/run_tests.sh -gselect=test_level_data_lint.gd`):
  3/3 tests passing, 290 asserts, 0 failures.
- Whole suite (`timeout 900 tools/run_tests.sh`):
  402 scripts, 1707 tests, 1704 passing, 3 risky/pending, 86991 asserts,
  0 failures (`test_results/junit.xml`: `failures="0"`, no `<failure>`/`<error>`).
  The 3 pending tests are the pre-existing GPU-only Neon Storm checks in
  `tests/gpu_fx/test_neon_storm.gd`; they are not in this file.

## KNOWN_ISSUES
`KNOWN_ISSUES` in the test file exempts stage file stems whose raw `waves`
array is not in non-decreasing spawn-time order:

- `stage_1` - wave 15 is at 42.0 s; wave 16 is at 30.5 s.
- `stage_2` - wave 15 is at 43.5 s; wave 16 is at 18.0 s.
- `stage_3` - shares the stage 2 prefix; wave 15 is at 43.5 s, wave 16 at 18.0 s.
- `stage_4` - shares the stage 2 prefix; wave 15 is at 43.5 s, wave 16 at 18.0 s.

These stages append extra waves after the original block; `StageDirector` sorts
by time at runtime, and `tests/levels/test_stage_data_lint.gd` already documents
the same raw-order limitation. Per the ticket, the data is not edited; only
`stage_5` (already time ordered) is checked. Fixing the shipped order is a data
ticket, not this one.

## Left
- Nothing for TST-35. If the stage data is later reordered, remove the matching
  entries from `KNOWN_ISSUES`.

## Assumptions
- "Stage music" means the music cues reachable from a `LevelDef`: its `music`,
  `boss_music`, and each `SegmentDef.music` in `LevelDef.track` (a `StageDef`
  itself has no music field).
- Boss references are a stage's `boss`, `mid_boss` and `extra_mid_bosses`; a
  missing `mid_boss`/`extra` is legal (`null` = mechanism off), but the main
  `boss` must be set.
- Levels are discovered from `data/levels/level_*.tres`; stages from every
  `.tres` in `data/stages/`.
