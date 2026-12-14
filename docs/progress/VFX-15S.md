# VFX-15S: headless-verifiable Neon Storm review fixes

## Done

- **S2:** the bench enables viewport GPU render-time measurement only when the GPU
  backend initializes, and records `gpu_render_time_measurement_enabled`. The
  `enable_gpu_render_time` helper accepts a measurement setter seam, so the GPU and
  CPU branches are testable without a RenderingDevice.
- **S3:** the pass metric is now the p95 of the completed Neon Storm step, not the
  vsync-limited frame delta. `GpuFieldCompute.last_dispatch_time_ms` measures the CPU
  time spent preparing and submitting the compute dispatch;
  `GpuField.last_step_time_ms` reads that value on GPU and times the existing CPU
  advance on the fallback. The bench samples the previous completed field step after
  warmup. Its top-level FrameStats summary, `pass_metric_p95_ms`,
  `measured_cost_p95_ms` and `headroom_ms` all use that step timer. Wall frame delta
  remains available as `frame_time`, and CPU setup, CPU render and GPU render timings
  remain separate supporting metrics. The dispatch timer is CPU submission time, not
  a claim about completed GPU execution; `render_time_gpu` is the GPU-side metric.
- **S4:** a supported renderer whose compute initialization fails now reports
  `backend: "gpu_failed"`, `gpu_init_failed: true`, `cpu_fallback: true` and the
  initialization error. The active backend remains the unchanged 1,200-mote CPU
  implementation. Unsupported/headless runs do not attempt initialization and retain
  their original `backend: "CPU"` status. Tests inject support and compute-factory
  Callables to reproduce supported-but-failed initialization headlessly.
- **S8:** result output is selected from both backend and rendering method. Canonical
  Forward+ GPU, Compatibility CPU and Forward+ failed-GPU runs write
  `captures/gpu_bench.json`, `captures/gpu_bench_cpu.json` and
  `captures/gpu_bench_gpu_failed.json`. Other renderer/backend combinations append a
  sanitized renderer tag, such as `gpu_bench_mobile.json` or
  `gpu_bench_cpu_forward_plus.json`, so they cannot overwrite the canonical files.
  The shared `write_result` helper is tested by writing and reading unique JSON files
  in a temporary user directory.

The CPU mote count, impulse formula, simulation order, damping, drift, wrapping and
MultiMesh update were not changed. No sprite keys or art/data assets were added.

## Tests run

The full GUT suite was deliberately not run in this sandbox, per the ticket rule.
Each focused command below exited successfully:

| Command | Result |
|---|---|
| `timeout 600 tools/run_tests.sh -gselect=test_neon_storm_review_fixes.gd` | 1 script, 4 tests, **4 passing**, 38 assertions, 0.415 s |
| `timeout 600 tools/run_tests.sh -gselect=test_neon_storm.gd` | 1 script, 4 tests, **1 passing, 3 expected pending**, 5 assertions, 0.429 s |
| `timeout 600 tools/run_tests.sh -gselect=test_gpu_field.gd` | 1 script, 3 tests, **3 passing**, 9 assertions, 0.429 s |
| `timeout 600 tools/run_tests.sh -gselect=test_gpu_field_cpu_fallback.gd` | 1 script, 6 tests, **6 passing**, 629 assertions, 0.920 s |
| `timeout 600 tools/run_tests.sh -gselect=test_tool_scripts_smoke.gd` | 1 script, 5 tests, **5 passing**, 16 assertions, 0.449 s |
| `timeout 600 tools/run_tests.sh -gselect=test_asset_contract.gd` | 1 script, 4 tests, **4 passing**, 453 assertions, 0.531 s |
| `timeout 600 tools/run_tests.sh -gselect=test_level_one_art.gd` | 1 script, 16 tests, **16 passing**, 518 assertions, 1.209 s |

The three pending tests in `test_neon_storm.gd` are
`test_impulse_semantics_match_cpu`, `test_status_reports_backend` and
`test_backend_is_gpu_when_device_available`; all report that no RenderingDevice is
available. The injected failure test emits its intentional CPU-fallback warning.
Import-generated artifacts outside the lease were removed after the runs.

## Left and assumptions

- **S5, S6 and S7 were not attempted.** Clear/compute/canvas barriers, uniform-buffer
  update behaviour under sustained dispatch, and GPU/CPU visual parity still require
  real GPU hardware and captures. The earlier S1 render-thread validation also
  remains hardware-only.
- No display-backed bench or real GPU test was run. Non-zero GPU render timing,
  actual dispatch cost/headroom, and the production GPU initialization path still
  need the T4 checklist in `docs/progress/VFX-15-REVIEW.md`.
- The support/factory and measurement-setter Callables are test seams only; their
  empty production defaults preserve the original RenderingServer and
  `GpuFieldCompute.new()` paths.
- GitHub CI on Ubuntu and Windows remains the full-suite gate (AC-099); no CI result
  is claimed here.
