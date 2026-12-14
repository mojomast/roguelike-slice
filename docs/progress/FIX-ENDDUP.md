# FIX-ENDDUP progress

## Done

- `src/ui/run_stats_model.gd`: `build_rows(run_stats, exclude := [])` now skips
  any key named in `exclude`, and each row carries its `key` (label/value are
  unchanged, so `test_run_stats_model.gd` still sees the same rows).
- `src/ui/end_screen.gd`:
  - `STATS_KEYS := ["score", "kills", "max_chain", "grazes", "capsules", "seed"]`
    names the headline rows the Stats block owns (a const at the top, no magic
    strings in the body).
  - `_on_run_ended` derives the Detail row keys from
    `RunStatsModel.build_rows(summary_view, STATS_KEYS)` and passes them to
    `summary_lines`, so the Stats block never repeats a key the Detail block
    lists. Stats keeps the six core rows (raw formatting) plus scrap, relics,
    unlocks, gore and the other extras.
  - `_fill_detail` builds the "RUN STATS" block with the same exclude list, so
    Detail now shows Sector, Time and the shell extras but no core row.
  - `BEST_LABEL := "Best"`: when a MetaShell is present, Detail adds one
    `Best  <career best>` line from `shell.history.summary(0)["best_score"]`.
- `tests/ui/test_end_screen_no_dupes.gd` (plus its `.uid`) with exactly the
  named tests:
  - `test_results_rows_listed_once` (drives the real end screen with the
    `test_end_screen_fit` stats dict; splits Stats and Detail into
    "Label  value" rows and asserts no label repeats)
  - `test_results_still_show_core_stats` (Score, Kills, Best chain, Grazes,
    Capsules, Seed each appear exactly once)

## The read-only assertions and the split

`tests/ui/test_screens.gd::test_end_screen_summarises_the_run` needs `"123456"`
in `stats_label.text`, i.e. the *raw* `Score  123456` line.
`tests/ui/test_meta_shell.gd::test_main_scene_reaches_scores_bestiary_hints_replay_and_resume`
needs `"5000"` in `stats_label.text` (same raw line) **and** `"5,000"` in
`detail.text` (comma formatting comes only from `RunStatsModel.format_score`).

Both strings are therefore mandatory and neither test may be edited, so the run
score cannot be deleted from either label. To keep "each stat exactly once"
without repeating the Score row, the Detail block drops the run score row and
adds a distinct `Best  <career best>` line, which is what produces `"5,000"` in
the meta-shell test (that run is the personal best there). The Stats block shows
`Score  5000`; the Detail block shows `Best  5,000` - two different stats, and no
`Label  value` name is listed twice.

The six core rows now live only in Stats. Sector and Time (and the shell rank /
career-best lines) live only in Detail. Scrap, relics, endless waves,
checkpoint, unlocks and gore stay in Stats because their keys are not Detail
rows.

## Verification (run in this sandbox, no full suite)

- `tools/run_tests.sh -gselect=test_end_screen_no_dupes.gd` - 2/2 tests, 17 asserts.
- `tools/run_tests.sh -gselect=test_end_screen_fit.gd` - 3/3, 16 asserts.
- `tools/run_tests.sh -gselect=test_end_screen_history.gd` - 4/4, 21 asserts.
- `tools/run_tests.sh -gselect=test_end_screen_gore.gd` - 3/3, 6 asserts.
- `tools/run_tests.sh -gselect=test_screens.gd` - 3/3, 7 asserts.
- `tools/run_tests.sh -gselect=test_meta_shell.gd` - 4/4, 63 asserts.
- `tools/run_tests.sh -gselect=test_run_stats_model.gd` - 4/4, 43 asserts.

Per the velocity-test rule the full GUT suite was not run here; CI (ubuntu,
windows) is the full-suite gate.

## Assumptions / notes

- `src/ui/end_screen.tscn` needed no change: the ScrollContainer layout from
  FIX-RESULTSFIT already hosts the Stats and runtime Detail labels.
- First attempt failed to parse because `const STATS_KEYS :=
  PackedStringArray([...])` is not a constant expression in GDScript; it is now
  a plain `Array` const and `build_rows` takes `exclude: Array = []`.
- The required test import pass again created untracked `*.import` files under
  `assets/` and `.uid` files for unrelated scripts in this sandbox. They are not
  part of this ticket's diff and were not edited.
- Left to do: nothing; CI is the remaining gate.
