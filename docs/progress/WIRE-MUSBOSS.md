# WIRE-MUSBOSS progress

## Done

- Wired each shipped level's `LevelDef.boss_music` to its own boss loop in
  `data/levels/level_1.tres` .. `level_5.tres` (one new `ext_resource` line and
  one `boss_music = ExtResource(...)` line per file; ids are unique inside each
  file and no `load_steps` header exists in these resources, so none needed
  changing):
  - `level_1` -> `res://data/music/boss_neon_synthwave.tres`
  - `level_2` -> `res://data/music/boss_hardsurface_pixel.tres`
  - `level_3` -> `res://data/music/boss_blood_flesh.tres`
  - `level_4` -> `res://data/music/boss_toon_cel.tres`
  - `level_5` -> `res://data/music/boss_biomech.tres`
- Added `tests/levels/test_level_boss_music.gd` (+ Godot-generated `.uid`) with
  exactly the two named tests:
  - `test_every_level_has_its_own_boss_music`: all five levels set a boss cue,
    each cue has the expected id, validates, is not the shared
    `res://data/music/boss.tres`, and all five resource paths are distinct.
  - `test_music_director_plays_level_boss_music`: for each level,
    `LevelLibrary.activate(level)` then `MusicDirector.boss_music()` returns that
    level's cue; with no active level it falls back to `soundtrack.boss`.
- Updated `docs/MUSIC.md`: five new cue-table rows for the per-level boss loops
  (title, use, tempo, bars, musical length) and a "Level -> boss loop" mapping
  table, noting `boss` remains the fallback.

## Test results seen

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_level_boss_music.gd`
  -> `2/2 passed` (52 asserts), `All tests passed!`.
- Whole suite: `timeout 900 tools/run_tests.sh` -> 394 scripts, 1678 tests,
  **1675 passing, 0 failures**, 3 pending (the three `tests/gpu_fx` Neon Storm
  tests pend because `RenderingDevice` is unavailable headless in this sandbox;
  pre-existing environment skip). `test_results/junit.xml` reports
  `failures="0"`.

## Left

- Nothing for this ticket. Review is by another model per AGENTS.md rule 7.

## Assumptions

- "None is data/music/boss.tres" is checked via `MusicDef.resource_path`, so the
  shared fallback cue is never used by a shipped level.
- Default behaviour with the new feature unused is unchanged: `boss_music()`'s
  fallback to `soundtrack.boss` is untouched, and the existing no-level
  `test_boss_warning_queues_boss_music` still passes.
- The import pass run by `tools/run_tests.sh` generated untracked `*.import`
  files under `assets/` and a few pre-existing `*.uid` files. They are Godot
  import side effects, not edits to owned files; no tracked asset or data file
  was changed outside the assigned list.
