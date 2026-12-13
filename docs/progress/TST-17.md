# TST-17: audio coverage (A)

## What is done

- Audited every `.gd` under `src/audio/` by grepping `tests/` for its
  `class_name` and its file basename.
- Only **`src/audio/sfx_synth.gd` (SfxSynth)** had no test naming either the
  class or the file, so it is the one script covered by this ticket.
- Added `tests/audio/test_audio_coverage_a.gd` (GUT, `extends GutTest`) with the
  required `test_coverage_file_loads_and_runs` plus four focused tests for the
  procedural synth. All behaviour asserted is current behaviour; no production
  code, data or assets were changed.

## Scripts covered

| Script | Status |
|---|---|
| `src/audio/sfx_synth.gd` (SfxSynth) | **Covered by this file** |

Tests in `tests/audio/test_audio_coverage_a.gd`:

- `test_coverage_file_loads_and_runs` (non-empty guard)
- `test_sfx_synth_make_builds_wav_metadata_and_length` — 16-bit mono WAV,
  `MIX_RATE`, one frame beyond the rendered duration, `get_length()` agrees.
- `test_sfx_synth_make_is_deterministic` — same notes/wave/volume/noise render
  byte-identical buffers (the fixed noise seed is the contract).
- `test_sfx_synth_wave_shapes_and_noise_change_the_data` — square, sine, saw and
  tri buffers differ, and the `noise` blend changes the buffer.
- `test_sfx_synth_empty_notes_makes_one_silent_frame` — empty note list yields a
  2-byte (one silent frame) WAV at `MIX_RATE`.

## Scripts already covered (not re-tested)

These already have a test that references their class or file name, so they are
outside the coverage-gap ticket:

| Script | Referenced by |
|---|---|
| `src/audio/audio_director.gd` (AudioDirector) | `tests/audio/test_audio_director.gd`, `tests/audio/test_sfx_bank.gd` |
| `src/audio/music_def.gd` (MusicDef) | `tests/audio/test_music_layers.gd`, `tests/audio/test_music_director.gd` |
| `src/audio/music_director.gd` (MusicDirector) | `tests/audio/test_music_director.gd`, `tests/audio/test_music_layers.gd`, `tests/stage/test_track_world.gd` |
| `src/audio/sfx_mix.gd` (SfxMix) | `tests/audio/test_sfx_bank.gd` |
| `src/audio/soundtrack_def.gd` (SoundtrackDef) | `tests/audio/test_music_layers.gd`, `tests/audio/test_music_director.gd` |

## Skipped

- `src/audio/audio.tscn` — a scene, not a script; needs the scene tree and is
  already exercised through `AudioDirector` tests.
- Anything requiring a window, GPU or a real audio device — explicitly out of
  scope. `SfxSynth` is a pure `RefCounted` builder, so it is headless-safe.

## Test results seen

- New file only (`tools/run_tests.sh -gselect=test_audio_coverage_a.gd`):
  **5/5 tests passed, 15 asserts**, exit 0.
- Whole suite (`timeout 900 tools/run_tests.sh`): **271 scripts, 1111 tests,
  1110 passing, 1 pending (`test_neon_storm.gd`, RenderingDevice unavailable),
  44056 asserts**, exit 0.

## Assumptions / notes

- No current behaviour looked like a bug, so no assertion was left out.
- The `SfxSynth` duration is derived from the latest `start + duration` across
  notes; the tests use durations whose sample count is exact at `MIX_RATE` so the
  frame-count assertion is stable.
- `AudioStreamWAV.get_length()` is a pure data-length calculation and does not
  require an audio device, which is why it is safe headless.

## Left

Nothing. The ticket's deliverables are complete and the suite is green.
