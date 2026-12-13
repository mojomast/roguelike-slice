# TST-31: Music data lint

## Done

- Added `tests/data/test_music_data_lint.gd` with exactly the three requested GUT test functions.
- The lint discovers every `data/music/*.tres` resource except `soundtrack.tres`, checks MusicDef loading, basename-matched non-empty ids, stream presence and minimum length, valid cue kinds, and loop tempo/bar/length consistency.
- The boss-cue test requires all five named resources, distinct ids and streams, and separation from `boss.tres` and its stream.
- Godot generated `tests/data/test_music_data_lint.gd.uid` during the import/test run.
- No production code, existing tests, music data, or music assets were changed.

## Test results

Command: `timeout 600 tools/run_tests.sh -gselect=test_music_data_lint.gd`

- Scripts: 1
- Tests: 3 total, 2 passing, 1 failing
- Assertions: 127/134 passing
- Time: 0.514 s
- `test_every_music_def_loads_and_has_a_stream`: passed for the 14 MusicDef cues currently present.
- `test_loop_cues_have_bpm_and_bars`: passed for every currently present loop.
- `test_each_level_boss_cue_is_distinct_and_not_the_shared_one`: failed because all five required per-level boss cue files are absent.

Command: `timeout 900 tools/run_tests.sh`

- Scripts: 388
- Tests: 1,660 total, 1,656 passing, 1 failing, 3 risky/pending
- Assertions: 85,752/85,759 passing
- Time: 595.046 s
- The only failing test is `test_each_level_boss_cue_is_distinct_and_not_the_shared_one`; no other suite regressions were reported.
- The three pending tests are the existing RenderingDevice-dependent Neon Storm tests.

## Known issues and blockers

`KNOWN_ISSUES` is empty. No loaded real cue failed the five-percent musical-length check, so no length exemption was needed.

The following required files do not exist in this checkout:

- `data/music/boss_neon_synthwave.tres`
- `data/music/boss_hardsurface_pixel.tres`
- `data/music/boss_blood_flesh.tres`
- `data/music/boss_toon_cel.tres`
- `data/music/boss_biomech.tres`

Their absence causes seven failed assertions in both runs: five file-existence assertions and the two final distinct-id/distinct-stream count assertions. TST-31 owns tests only and cannot add these resources or their audio streams. The owning music data/art ticket must supply them; the tests were not weakened to hide the missing content.

## Left

- Re-run the targeted test and whole suite after the five per-level boss MusicDef resources and distinct streams land.
- If a newly supplied real loop fails the length tolerance, document it here and add only that cue's basename to `KNOWN_ISSUES`.

## Assumptions

- Loop musical length uses the ticket's formula `bars * 4 * 60 / bpm`, with a tolerance of five percent of the expected length.
- Distinct streams are checked by loaded AudioStream resource identity; Godot's resource cache makes references to the same shipped stream compare identical.
- `soundtrack.tres` is excluded only from general MusicDef discovery because it is a SoundtrackDef; the shared `boss.tres` remains covered by all general cue checks.
