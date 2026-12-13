# REPLAY-1: deterministic input recording format

## Done

- Added `src/core/input_recording.gd` (`class_name InputRecording`,
  `RefCounted`, standalone and headless-safe).
- Header fields: `version`, `seed`/`seed_value`, `mode`, `pressure`. The binary
  header stores version `u8`, seed `s64`, mode as `u16` length + UTF-8 bytes,
  and pressure `s16`.
- Per-frame input is a bitmask built from `InputRecording.BTN` (`up`, `down`,
  `left`, `right`, `fire`, `bomb`, `pick`, `pause`) plus an optional analog aim
  `Vector2` quantised to 1/64. Quantisation is exposed as `quantise_aim`.
- `record(bits, aim)` appends frames; `finish()` returns a `PackedByteArray`
  with run-length encoding of identical consecutive frames (repeat count,
  bits, aim x/y) and a trailing CRC-32 checksum over every preceding byte.
  The CRC-32 (reflected `0xEDB88320`) is implemented inline; no external
  library is used.
- `from_bytes(bytes)` verifies magic `CDR1`, version, lengths, run totals and
  the checksum before trusting data, returning `null` on any failure.
- Playback API: `frame_at(i)`, `frame_count()`, `next_frame()` (Player-style
  cursor), `has_next()`, `reset_playback()`.
- Save/load helpers with an injectable path, default `user://replay.bin`:
  `save_to(path)` and `from_bytes`-backed `load_from(path)`.
- Added `tests/core/test_input_recording.gd` with exactly the four named tests:
  `test_record_and_playback_round_trip`, `test_rle_compresses_idle_frames`,
  `test_rejects_corrupt_data`, `test_header_round_trip`.
- Godot's import pass created `src/core/input_recording.gd.uid` and
  `tests/core/test_input_recording.gd.uid`; both are part of the change.
- No existing files were edited. Changes are uncommitted.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_input_recording.gd`
  - 1 script, 4 tests, 4 passing, 0 failing, 1253 asserts.
- `timeout 900 tools/run_tests.sh`
  - 288 scripts, 1149 tests, 1146 passing, 0 failing, 3 pending/risky,
    50326 asserts, 357.019 s, exit code 0.
  - The 3 pending tests are the pre-existing GPU-only Neon Storm tests; no
    RenderingDevice is available headlessly.
  - The new file's four tests are listed as passing in the full run.

## Left / assumptions

- Wiring the recorder into `RunController`, autoplay and the title/UI is a
  later WIRE ticket; this ticket only delivers the standalone format.
- The replay is fixed-rate input only. It assumes the run seed and mode in the
  header fully determine everything else, which matches the project's
  determinism rule.
- The aim quantisation grid is fixed at 1/64 of a unit, so a round trip is
  accurate to within half a quantum (asserted with a 1/64 tolerance).
- Importing the project generates many untracked `*.import` artifacts in this
  checkout; they were removed after the final test run so only the assigned
  files remain in the working tree.
