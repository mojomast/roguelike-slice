# TOOL-1: Headless content report

## Done
- `tools/content_report.gd`: read-only SceneTree tool. Loads every `.tres` in
  the nine content folders, prints a markdown count table, then lists the
  unique enemy ids each level's stage waves spawn. Writes no files.
- `tools/content_report_lib.gd`: `ContentReportLib` RefCounted with static
  `resource_paths(dir)`, `count_resources(dir)` and `format_table(rows)`, plus
  the `DATA_FOLDERS` list. No scene tree access.
- `tests/tools/test_content_report.gd`: the three named contract tests
  (`test_count_resources_counts_tres_files`, `test_format_table_is_markdown`,
  `test_every_data_folder_has_at_least_one_resource`). Fixtures use `user://`.

## Test results
- `tools/run_tests.sh -gselect=test_content_report.gd`: 3/3 passing, 19 asserts.
- Full `timeout 900 tools/run_tests.sh`: 279 scripts, 1129 tests, 1126 passing,
  3 pending/risky (the headless `RenderingDevice` GPU cases in
  `tests/gpu_fx/test_neon_storm.gd`), 44787 asserts, ~285 s. JUnit reports
  `failures="0"`; the pending cases are environmental and predate this ticket.
- Manual tool run (`godot --headless --path . -s tools/content_report.gd`):
  360 resources loaded; counts upgrades 84, modifiers 17, enemies 73, bosses 16,
  weapons 26, fusion/recipes 30, patterns 102, levels 5, typing/words 7; all five
  levels listed their wave enemy ids.

## Assumptions
- "under data/levels" means the level `.tres` files directly in that folder;
  `data/levels/palettes` and `data/levels/tracks` are separate content and are
  not recursively folded into the count.
- Enemy ids come from each stage's `WaveDef.enemy`; bosses and mid-bosses are
  listed separately from wave spawns in the data model and are not included.
