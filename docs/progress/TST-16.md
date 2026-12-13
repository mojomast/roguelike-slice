# TST-16: Level helper unit tests

## Done

Added test-only coverage for the level helpers that had no direct tests. No
production code, data, assets or existing tests were changed.

- `tests/levels/test_level_palette.gd` (+ `.gd.uid`), 3 tests:
  - `test_every_level_has_a_valid_palette` (AC-001) - every
    `LevelLibrary.all()` level references a palette with a non-empty id, and
    all 19 colours have finite components in `0..4` and alpha in `0..1`.
    The ceiling is 4 rather than 1 because `LevelPalette` documents values
    above 1.0 as intentional HDR bloom input.
  - `test_palette_ids_are_unique` - no two levels share a palette id.
  - `test_every_palette_accent_differs_from_background` - the palette's
    `player_accent` keeps at least 0.35 Euclidean RGB distance from `bg` and
    is brighter (relative luminance) than it.
- `tests/levels/test_background_layer_def.gd` (+ `.gd.uid`), 2 tests:
  - `test_background_layers_have_valid_speed_and_keys` - every
    `BackgroundLayerDef` referenced by `backgrounds` or `boss_backgrounds` has
    a non-empty texture `key`, a non-empty `placeholder`, a finite positive
    speed below 5000 px/s, and a tint alpha in `0..1`.
  - `test_background_layers_have_valid_z_order` - once a `front` layer
    appears, no background layer follows it, and each list has at most one
    foreground layer.
- `tests/levels/test_level_def_integrity.gd` (+ `.gd.uid`), 4 tests:
  - `test_every_level_has_a_unique_id` - every shipped level has a non-empty,
    unique id.
  - `test_library_order_matches_level_numbers` - library position `i` has
    `order == i + 1`, id `level_<i + 1>`, and non-decreasing order.
  - `test_track_references_load` - every level names a stage; a level with a
    track has a non-empty resource path, `ResourceLoader.exists()` is true,
    the track has segments, and `track.validate()` is clean.
  - `test_boss_time_is_inside_stage_duration` (AC-002) - every level names a
    boss, has a positive stage duration, and its boss warning time is finite,
    positive and earlier than the level's playable time. A configured
    mid-boss must also arrive after the stage starts and before it ends.
- `docs/progress/TST-16.md` (this file).

## Boss-time definition

A tracked level derives its boss warning from the track's boss arena:
`LevelTrackDef.compose_stage(stage).duration` (which is
`boss_warning_time()`). Its playable time is
`track.time_at_distance(track.max_distance(), stage.scroll_speed)`, i.e. the
time to scroll the whole track. A tiled level (no track) uses
`stage.duration` for the boss time and
`stage.duration + stage.boss_warning_time` for playable time. All shipped
levels pass.

## Test results seen

- Focused, `timeout 600 tools/run_tests.sh -gselect=test_level_palette.gd`:
  1 script, 3/3 tests passed, 786 asserts, 0.652 s.
- Focused, `timeout 600 tools/run_tests.sh -gselect=test_background_layer_def.gd`:
  1 script, 2/2 tests passed, 257 asserts, 0.521 s.
- Focused, `timeout 600 tools/run_tests.sh -gselect=test_level_def_integrity.gd`:
  1 script, 4/4 tests passed, 92 asserts, 0.689 s.
- Whole suite, `timeout 900 tools/run_tests.sh`:
  269 scripts, 1106 tests, 1105 passing, 1 risky/pending
  (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`, pending
  because RenderingDevice is unavailable headless - pre-existing), 0 failures,
  43437 asserts, 207.98 s. `test_results/junit.xml` reports
  `failures="0"`.

## Assertions intentionally left out (current data)

None. Every intended assertion passes on the shipped `data/levels/*.tres`; no
data problem was found, so nothing was omitted for that reason.

## Assumptions

- "Accent" is taken to be `LevelPalette.player_accent`, the palette's bright
  hero accent. The distinctness threshold (0.35 RGB) and the luminance
  comparison are chosen to reject a near-invisible accent without demanding a
  specific art direction.
- `BackgroundLayerDef` has no explicit "static" field today. A zero speed
  would therefore be an unintentional frozen layer, so the test requires
  `speed > 0` for every referenced layer. If a static flag is added later,
  this test should learn about it in the ticket that owns the helper.
- Z order is expressed only by the `front` flag: all background layers come
  before foreground layers, and at most one foreground layer is allowed.

## Left

Nothing. The three files are uncommitted, as required.
