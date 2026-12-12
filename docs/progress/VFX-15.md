# VFX-15: Neon Storm compute field

## Done

- Added `GpuFieldCompute`, using the main `RenderingDevice`, separate position,
  velocity and depth storage buffers, a std140 uniform buffer with up to 16 impulses
  per dispatch, and a 64-thread compute pipeline. The default GPU field has 65,536
  motes; `GpuField.gpu_capacity` allows the bench to request another count of at
  least 50,000.
- The compute shader applies the CPU radial impulse formula, damping, drift and wrap
  rules. It writes velocity heat colours and short mote streaks into an RGBA16F
  storage texture exposed as `Texture2DRD`. Runtime GPU code has no buffer/texture
  readback and no `sync()` call.
- `GpuField` selects GPU only when the existing support check passes and compute
  initialization succeeds. Compatibility, headless and initialization failures retain
  the existing 1,200-mote CPU implementation. `gpu_implemented()` is true only when
  that support check finds a usable renderer and `RenderingDevice`.
- Added a fixed-size pending-impulse ring (256 entries), consuming at most 16 per
  frame without per-frame array allocation. Uniform bytes are reused and updated in
  place.
- Added `tools/gpu_bench.tscn` and `.gd`. The bench forces a 1920x1080 window, warms
  up for 60 frames, applies one impulse per frame, measures the requested duration,
  and writes p50/p95 and supporting timing data to `captures/gpu_bench.json`. The
  capture is gitignored and was not added.
- Added the three required tests in `tests/gpu_fx/test_neon_storm.gd`. The GPU impulse
  test performs readback directly in test code only, comparing every test mote against
  the CPU formula with `dt = 0` so damping and drift do not obscure impulse parity.

## Verification in this sandbox

- `godot --headless --path . --import`: passed. The later test-runner import also
  produced an `RDShaderFile` for `neon_storm.glsl`.
- `timeout 170 tools/run_tests.sh -gselect=test_neon_storm.gd`: passed; 2 passing,
  1 expected pending (`test_impulse_semantics_match_cpu`), 12 assertions.
- `timeout 170 tools/run_tests.sh -gselect=test_run_sim.gd`: passed; 3/3.
- `timeout 170 tools/run_tests.sh -gselect=test_autopilot_v2.gd`: passed; 3/3.
- `timeout 170 tools/run_tests.sh -gselect=test_level3_autopilot.gd`: first run had
  all gameplay checks green but failed the existing 20 s wall-clock budget at
  24.659 s. A separate rerun passed 3/3 in 57.16 s total. No sim or test code changed.
- `timeout 900 tools/run_tests.sh`: passed; 181 scripts, 705 tests, 704 passing and
  the same single expected pending test, 15,891 assertions in 155.874 s. The existing
  `tests/gpu_fx/test_gpu_field.gd` remained green.
- `git diff --check`: passed.

## UNVERIFIED on a real GPU

No `RenderingDevice` exists in this sandbox, so none of the following has been
executed or visually checked:

1. NVIDIA/T4 driver compilation of the imported SPIR-V, pipeline creation, storage
   buffer uploads, std140 impulse layout, RGBA16F storage-image writes, texture clear,
   dispatch bounds and `Texture2DRD` canvas sampling.
2. Main-`RenderingDevice` command ordering with the project's render-thread mode,
   including texture-clear/compute/canvas barriers and resource cleanup during scene
   and renderer shutdown.
3. Actual appearance: mote visibility, orientation, additive blending, overlapping
   image writes, parallax streaks, heat colours, wrapping and the absence of trails
   across wrap boundaries.
4. `test_impulse_semantics_match_cpu` on hardware, including its explicit test-only
   readback. It remains pending here and is not evidence of GPU numerical parity yet.
5. Sustained 50,000+ mote dispatch, 16 simultaneous impulses, pending-ring overflow
   behaviour, and long-run stability. Mobile and non-T4 driver support are also
   unverified.
6. The bench scene end to end: forcing 1080p, collecting CPU setup/GPU render metrics,
   writing valid JSON, and the required T4 p95 <= 16.7 ms result. Compatibility bench
   execution is unverified separately from the headless CPU-fallback tests.
7. The T4 GPU capture, Compatibility CPU capture and visual comparison. Kyle still
   needs to run the GPU build/bench and both captures from ARCHITECTURE.md section 10;
   `captures/gpu_bench.json` and capture videos remain uncommitted outputs.
