# TST-21 — Coverage gap A (player/pickups/weapons/stage)

## Done

- Found scripts in `src/player/`, `src/pickups/`, `src/weapons/` (including
  `fusion/`) and `src/stage/` (including `track/`) with no test that references
  their `class_name` or file name, by grepping `tests/` for each. The four
  uncovered scripts were all pure/headless-safe and are covered:
  - `src/player/human_intent.gd` (`HumanIntent`)
  - `src/weapons/fusion/fusion_presenter.gd` (`FusionPresenter`)
  - `src/stage/track/track_chunk.gd` (`TrackChunk`)
  - `src/stage/track/track_terrain_chunk.gd` (`TrackTerrainChunk`)
- Added one new test file, `tests/player/test_player_pickups_coverage_a.gd`,
  with the required `test_coverage_file_loads_and_runs` plus 13 focused tests
  (14 total) asserting current behaviour only:
  - HumanIntent: auto-fire default, fire action when auto-fire is off, movement
    vector, and the power press buffer (blocked, activation, spent).
  - FusionPresenter: one `fusion_changed` per core state/rules, absorbed gun
    display names in the signal, and `fusion_ignited` with the recipe id.
  - TrackChunk: strip span width and name, overlap fade (zero on the first
    chunk), placeholder state and art path for missing art.
  - TrackTerrainChunk: terrain path, placeholder when layer art is missing,
    front flag/name and segment selection.
- Godot generated `tests/player/test_player_pickups_coverage_a.gd.uid`
  (`uid://dcpo1i0q3nn34`); it is kept for the diff.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_player_pickups_coverage_a.gd`
  -> 1 script, 14/14 tests passed, 37 asserts, exit 0.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 271 scripts, 1120 tests, 1119 passing, 0 failing, 1 pre-existing
  pending/risky (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`,
  "RenderingDevice is not available"), 44078 asserts, exit 0.

## Skipped uncovered scripts

- None. The only four scripts with no referencing test were all safe headless,
  so all four are covered.
- Everything else in the four folders already has at least one test naming its
  class or file, so it is outside this coverage gap (for example `MedalChain` in
  `tests/pickups/test_medals.gd`, `MissileSwarm` in
  `tests/weapons/test_missile_variants.gd`, `WeaponSystemFire` in
  `tests/weapons/test_weapon_system_split.gd`, `EssenceDef`/`FusionPayloads` in
  `tests/weapons/test_fusion.gd`, `TrackArt`/`TrackLoopLayer`/`TrackPlaceholder`
  in `tests/stage/test_track_streamer.gd`).

## Assumptions / notes

- No assertions were dropped for current-data failures; no current behaviour
  looked like a bug.
- `HumanIntent`'s buffer test seeds the private `_power_buffer` so it does not
  depend on `Input.is_action_just_pressed` frame state, and awaits one process
  frame before asserting the buffer is spent. The first whole-suite run exposed
  that another test could leave `power` just-pressed in the same frame; the
  awaited frame makes the assertion independent of suite order.
- `FusionPresenter` tests exercise the real `EventBus` signals and the `VFX`
  autoload headlessly (`fusion_absorb` and `boomstick` ignition) without a GPU;
  they passed.
- `TrackChunk`/`TrackTerrainChunk` tests build a synthetic `LevelTrackDef` whose
  `art_root` points at a missing `res://data/levels/tracks/tst21_missing`
  folder, so they assert placeholder behaviour without reading or writing any
  art under `assets/`.
- Only the three assigned paths were added; no production code, data, assets or
  existing tests were edited.
