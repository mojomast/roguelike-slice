# WIRE-DUCK progress

## Done

- `src/audio/audio_director.gd` keeps one `DuckPlanner` (`_duck`).
- Each hook is classified at the top of the file by `HOOK_CHANNEL` / `HOOK_PRIORITY`
  (voice, boss_stinger, sfx; unknown hooks are sfx priority 0).
- `play_at_time()` asks the planner to admit the voice and drops the request when
  the channel is full of strictly higher-priority voices. The existing per-hook
  `SfxMix` slot stealing still handles equal-priority voices.
- `_process(delta)` advances the planner clock, then applies
  `DuckPlanner.target_music_db()` as a relative offset on the `Music` bus via
  `MusicDirector.ensure_bus()` + `AudioServer.set_bus_volume_db()` (the same bus
  surface `MusicDirector.duck()` uses). `music_director.gd` was not edited.
- The offset is only written when it changes, so a mix of ordinary SFX leaves the
  music bus untouched (default mix unchanged).
- New test file with the exact ticket names:
  - `tests/audio/test_audio_director_ducking.gd`
  - `tests/audio/test_audio_director_ducking.gd.uid`

## Test results

Run individually with `timeout 600 tools/run_tests.sh -gselect=<file>`:

| File | Tests | Result |
|---|---|---|
| `test_audio_director_ducking.gd` | 3 | 3 passing |
| `test_audio_director.gd` | 2 | 2 passing |
| `test_sfx_bank.gd` | 9 | 9 passing |
| `test_duck_planner.gd` | 4 | 4 passing |
| `test_audio_coverage_a.gd` | 5 | 5 passing |
| `test_audio_misc_coverage_a.gd` | 20 | 20 passing |
| `test_music_director.gd` | 14 | 14 passing |
| `test_music_layers.gd` | 3 | 3 passing |
| `test_boss_music_l1.gd` | 3 | 3 passing |
| `test_boss_music_l2.gd` | 3 | 3 passing |
| `test_boss_music_l3.gd` | 3 | 3 passing |
| `test_boss_music_l4.gd` | 3 | 3 passing |
| `test_boss_music_l5.gd` | 3 | 3 passing |
| `test_stage_music_l3.gd` | 4 | 4 passing |
| `test_asset_contract.gd` | 4 | 4 passing |
| `test_level_one_art.gd` | 16 | 16 passing |

No sprite keys were added, so the asset contract is unchanged.

## Left

- Nothing in the ticket scope. Full GUT suite is left to GitHub CI per the test
  rule (ubuntu + windows).

## Assumptions

- `MusicDirector.ensure_bus()` is a read-only helper call; `music_director.gd`
  itself is untouched.
- The duck offset is applied relatively so it composes with whatever base level
  `MusicDirector` set, instead of overwriting it.
- `play_at_time()` advances the planner clock to the supplied `now` so the
  existing `test_sfx_bank.gd` voice-cap simulation (which passes its own clock)
  keeps its expiry behaviour.
- `play_at_time()` returning false now also covers a lower-priority voice being
  refused at a full channel; the throttle/unknown-hook behaviour is unchanged.
