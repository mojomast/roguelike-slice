# VFX-15C: CPU-verifiable VFX-15 review fixes

## Done

Applied only the review items that can be checked without a RenderingDevice. The
CPU field simulation, compute shader, uniforms, render-thread handoff, barriers and
splat rendering were not changed.

## Applied

| Finding | Change | Status |
|---|---|---|
| S2 | `tools/gpu_bench.gd` enables viewport render-time measurement. GPU render-time summaries and the latest sample remain in the JSON and are explicitly zero on the CPU backend. | Applied |
| S3 | Added separate `render_time_cpu` / `render_time_cpu_ms` measurements alongside the existing CPU setup, frame-delta and GPU timings. The top-level frame-delta p95 is unchanged. Added `measured_cost_p95_ms` and `headroom_ms`, where headroom is 16.7 ms minus the larger of CPU setup plus CPU render p95 and GPU render p95. | Applied |
| S4 | `test_status_reports_backend` now pends without a supported RenderingDevice and fails if a supported device selects the CPU backend. Added `test_backend_is_gpu_when_device_available`, with the same clean headless pending behaviour. | Applied |
| S8 | GPU runs write `captures/gpu_bench.json`; CPU and Compatibility runs write `captures/gpu_bench_cpu.json`, including runs where GPU initialization fails. | Applied |
| S9 | `gpu_implemented()` is now instance state and is true only for a selected, ready GPU compute backend. `gpu_supported()` retains the old renderer/device capability query, so failed initialization reports `gpu_implemented: false` with `backend: CPU`. | Applied |
| S1 | Main-RenderingDevice thread affinity still requires hardware validation. | T4 run required |
| S5 | Clear/compute/canvas ordering and barriers still require hardware validation. | T4 run required |
| S6 | Uniform-buffer update behaviour under sustained dispatch still requires hardware validation. | T4 run required |
| S7 | GPU/CPU splat coverage, brightness, streaks and heat parity still require captures. | T4 run required |

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_neon_storm.gd`: 1 script, 4 tests,
  1 passing, 3 expected pending, 5 assertions, 0.427 s. The pending tests were
  `test_impulse_semantics_match_cpu`, `test_status_reports_backend` and the new
  `test_backend_is_gpu_when_device_available`; all reported that no RenderingDevice
  is available. The CPU fallback test passed.
- `timeout 600 tools/run_tests.sh -gselect=test_gpu_field.gd`: 1 script, 3 tests,
  3 passing, 9 assertions, 0.447 s.
- `timeout 900 tools/run_tests.sh`: 258 scripts, 1,057 tests, 1,054 passing,
  3 expected pending, 39,333 assertions, 208.51 s. The full suite exited
  successfully. All five `test_typing_levelN.gd` files passed 8/8, including every
  roster-enemy wave pin. `test_autopilot_v2.gd::test_seeds_zero_to_seven_win` and
  the level 3/4/5 seeded autopilot and boss-defeat checks passed. The runner emitted
  its existing exit-time ObjectDB/resource warnings after the green summary.

## Left and assumptions

- No GPU or display-backed bench was run in this sandbox. Non-zero GPU timings,
  the supported-device assertions, impulse readback and the two output files still
  need the T4 checklist in `docs/progress/VFX-15-REVIEW.md`.
- The wall-frame p95 remains available for the original end-to-end budget check;
  `headroom_ms` is the separate render-cost metric and is not derived from the
  vsync-limited frame delta.
- Only the four VFX-15C leased files are part of the final diff. Import-generated
  artifacts outside the lease were removed after the test run.
