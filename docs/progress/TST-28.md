# TST-28 progress: audio misc coverage A

## Done

- Added `tests/audio/test_audio_misc_coverage_a.gd` (20 tests, 472 assertions)
  with `test_coverage_file_loads_and_runs` plus 2-4 focused tests per covered
  script. Test-only change: no production code, data, assets or existing tests
  touched.
- Godot generated `tests/audio/test_audio_misc_coverage_a.gd.uid` during the
  import pass; it is kept with the new test file.

## Scripts covered

All are pure/headless-safe. None opens an audio device or plays a stream.
MusicDirector is exercised through defaults, constants and its shipped data
only; the node is never added to the tree, so `_ready` (AudioStreamPlayers,
EventBus connections) does not run.

- `src/audio/sfx_mix.gd` (SfxMix): known table values, unknown-hook defaults,
  bus name and base/default constants.
- `src/audio/soundtrack_def.gd` (SoundtrackDef): `all_cues()` ordering and
  de-duplication, ignoring null/non-MusicDef entries, `for_style()` fallback.
- `src/audio/music_director.gd` (MusicDirector): exported defaults, intensity
  constants matching MusicDef layer order, duck/silent/fade constants, and the
  shipped `DEFAULT_SOUNDTRACK` loading as a SoundtrackDef.
- `src/run/blood_milestones.gd` (BloodMilestones): unknown stats count as zero,
  `unlocked()` returns a defensive copy, `reset()` is idempotent and the next
  run can unlock again. (Complements `tests/run/test_blood_milestones.gd`.)
- `src/pickups/medal_chain.gd` (MedalChain): `next_value()` does not advance,
  custom/empty `values`, last-value repeat, `miss()`/`reset()`. (Complements
  `tests/pickups/test_medals.gd`.)
- `src/core/seeded_rng.gd` (SeededRng): certainty bounds for `chance()`,
  empty-input `pick()`/`weighted_pick()`, `shuffled()` leaves its input alone
  and is seed-stable. (Complements `tests/core/test_seeded_rng.gd`.)

The six scripts named by the ticket all already had a test referencing their
class name, so this file adds complementary behaviour coverage rather than
filling a completely empty gap.

## Scripts skipped and why

- `src/audio/audio_director.gd`: plays streams and is already covered by
  `tests/audio/test_audio_director.gd` / `test_sfx_bank.gd`.
- `src/audio/sfx_synth.gd`: builds AudioStreamWAV buffers; outside the ticket's
  named audio scope and not needed for this file.
- `src/audio/music_def.gd`: already covered by `test_music_director.gd` and
  `test_music_layers.gd`.
- `src/run/gore_stats.gd`, `src/run/modifier_def.gd`: outside the ticket's named
  scope; GoreStats already has `tests/run/test_gore_run_stats.gd`.
- `src/pickups/essence_orb.gd`, `src/pickups/pickup_field.gd`: outside the
  ticket's named scope; already covered by `tests/weapons/test_essence_orbs.gd`
  and pickup/integration tests.
- Other `src/core/*.gd`: not part of this ticket's named scope.

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_audio_misc_coverage_a.gd`:
  1 script, 20 tests, 20 passing, 472 assertions, 0.453 s.
- `timeout 900 tools/run_tests.sh`: 279 scripts, 1146 tests, 1143 passing,
  3 pending, 0 failures, 45,240 assertions, 280.902 s. JUnit reports
  `failures="0" tests="1146"`. The 3 pending tests are the pre-existing
  RenderingDevice-gated cases in `tests/gpu_fx/test_neon_storm.gd` (headless
  sandbox has no RenderingDevice); they are not part of this ticket.

## Left / assumptions

- Nothing left.
- No current behaviour looked like a bug, so no assertion was withheld.
- The import pass also generated untracked `.uid`/`.import` files for existing
  assets and scripts in the sandbox checkout. They are not part of this ticket
  and are left untouched; `git diff HEAD` contains only the new test file, its
  `.uid`, and this note.
