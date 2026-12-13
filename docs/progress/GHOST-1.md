# GHOST-1: GhostTrail

## What is done

- `src/run/ghost_trail.gd` — `class_name GhostTrail extends RefCounted`, standalone
  (no Node tree, no autoload, no RNG/time calls).
  - `record(t, pos)` stores a sample at most every `SAMPLE_DT` seconds; the first
    sample is always kept; once `MAX_SAMPLES` is reached later samples are ignored
    and `truncated()` returns true.
  - `position_at(t)` linearly interpolates between samples and clamps to the
    first/last sample outside the window.
  - `duration()` is the span from the first to the last sample.
  - `to_packed()` emits sample count + base time + zigzag-varint, delta-encoded
    positions quantised to `QUANT` pixels; `from_packed()` restores within `QUANT`
    and returns an empty trail for empty or malformed input.
  - `sample_count()` helper for callers/tests.
  - All tuning values are `const`s at the top; no scattered magic numbers.
- `tests/run/test_ghost_trail.gd` — the four named contract tests.
- Godot generated `src/run/ghost_trail.gd.uid` and
  `tests/run/test_ghost_trail.gd.uid`, kept as part of this ticket.

## Test results observed

Named file first (iterating), then the whole suite:

- `timeout 600 tools/run_tests.sh -gselect=test_ghost_trail.gd`
  - Scripts: 1, Tests: 4, Passing: 4, Failing: 0, Asserts: 184.
- `timeout 900 tools/run_tests.sh`
  - Scripts: 358, Tests: 1541, Passing: 1538, Pending/Risky: 3, Asserts: 82836,
    Time: 758.6s.
  - The 3 pending tests are the pre-existing `tests/gpu_fx/test_neon_storm.gd`
    cases that require a RenderingDevice; this headless environment has no GPU
    device, so GUT marks them pending. `test_results/junit.xml` reports
    `failures="0"`.

Progress log:
- +0 min: read AGENTS.md, `src/run`, `src/core`, `tests/run`; wrote module and test.
- +10 min: named tests green after adding a `TIME_EPSILON` guard so 20/120 Hz
  sample timestamps survive double rounding.
- +25 min: whole suite green (pipeline exit is tail's; JUnit failures = 0).

## Assumptions

- `duration()` is the time span between the first and last sample (0 for 0-1
  samples). Recording normally starts at t=0, where this equals the last time.
- `from_packed()` reconstructs sample times as `base_time + i * SAMPLE_DT`, since
  `record()` samples on a fixed rate. Positions are what round-trip; a trail
  recorded at irregular absolute times keeps its positions but its reconstructed
  timeline is the fixed grid. `base_time` is stored as a 32-bit float.
- "Restores positions within QUANT" is met with distance error < QUANT
  (worst case ~QUANT * sqrt(2) / 2 ≈ 2.83 for QUANT = 4).
- Cap behaviour: the `MAX_SAMPLES`-th sample is stored; any later `record()` call
  flags `truncated()`.

## What is left

- No wiring (HUD/ghost rendering, persistence) — a later WIRE ticket owns that.
- No existing file was edited: no project.godot, autoload, scene or registration
  changes.

## Notes

- The engine import pass generated `.uid` sidecars for other pre-existing scripts
  and `.import` sidecars under `assets/` during the test runs. Those are engine
  output, not authored changes; only the five assigned paths were staged.
