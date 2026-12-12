# REV-VFX-15: independent review of the Neon Storm compute field

Reviewer: a model other than the author (rule 7), READ-ONLY. Base: `main` at
`eed4ad5`. Nothing outside this note was changed. No GPU is present in the sandbox
(`godot --headless` has no `RenderingDevice`), so the GPU path was reviewed by
reading; the one thing that could be proven headless was proven.

## What was read

`AGENTS.md`, `ARCHITECTURE.md` §10, the VFX-15 entry in `BACKLOG.md`,
`docs/progress/VFX-15.md`, `src/gpu_fx/gpu_field.gd`,
`src/gpu_fx/gpu_field_compute.gd`, `src/gpu_fx/frame_stats.gd`,
`assets/vfx/shaders/compute/neon_storm.glsl`, `tools/gpu_bench.gd`,
`tools/gpu_bench.tscn`, `tests/gpu_fx/test_gpu_field.gd`,
`tests/gpu_fx/test_neon_storm.gd`, plus `project.godot`, `event_bus.gd` and the
4.8 class reference generated with `--doctool` (used only to confirm API signatures).

## 1. RenderingDevice API use

### 1.1 API calls and signatures

All calls used exist in the 4.8 API (checked against the 4.8 `RenderingDevice`
class reference): `shader_create_from_spirv`, `compute_pipeline_create`,
`compute_pipeline_is_valid`, `storage_buffer_create`, `uniform_buffer_create`,
`texture_create`/`texture_clear`, `uniform_set_create`, `compute_list_*`,
`buffer_update`, `free_rid`. Signatures and argument order match:

- `src/gpu_fx/gpu_field_compute.gd:154-158` — shader from SPIR-V, pipeline, then
  `compute_pipeline_is_valid`; correct for 4.8.
- `src/gpu_fx/gpu_field_compute.gd:177-180` — three storage buffers created from
  `PackedVector2Array`/`PackedFloat32Array` byte arrays and a 320-byte uniform
  buffer; sizes match the shader arrays.
- `src/gpu_fx/gpu_field_compute.gd:187-199` — `RDTextureFormat` with
  `DATA_FORMAT_R16G16B16A16_SFLOAT`, `TEXTURE_USAGE_SAMPLING_BIT |
  TEXTURE_USAGE_STORAGE_BIT | TEXTURE_USAGE_CAN_COPY_TO_BIT`, then
  `texture_is_format_supported_for_usage`, `texture_create`, `texture_clear`.
- `src/gpu_fx/gpu_field_compute.gd:208-217` — one set, five bindings (0-2 storage
  buffers, 3 uniform buffer, 4 image), uniform set built against the shader (not
  the pipeline); correct.
- `src/gpu_fx/gpu_field_compute.gd:100-107` — per-frame `buffer_update`,
  `texture_clear`, then `compute_list_begin`/bind pipeline/bind set/dispatch/
  `compute_list_end`.
- `src/gpu_fx/gpu_field_compute.gd:203-204` — `Texture2DRD.texture_rd_rid` set to
  the RD texture. Runtime code never reads a buffer or texture back (grep of
  `src/gpu_fx` finds no `buffer_get_data`, `texture_get_data` or `sync()`); the only
  readback is test code (`tests/gpu_fx/test_neon_storm.gd:29-38`).

The shader was imported headless: `RDShaderFile.base_error` is empty,
`compile_error_compute` is empty, and the compute bytecode is 10,792 bytes. So the
GLSL compiles with 4.8's glslang and the `#[compute]` import path works.

### 1.2 Push constants, uniform layout, dispatch

- No push constants are used. The 16 impulses are in a std140 uniform buffer, which
  is allowed by §10 ("impulse uniform array"). Push-constant size/alignment is
  therefore not applicable.
- `PARAMS_BYTES = 320` with offsets 0/4/8/12 (field rect), 16-28/32-44 (colours),
  48 (`dt`), 52 (`mote_count`), 56 (`impulse_count`), 60 (`frame_index`), 64 + 16*i
  (impulses) — `src/gpu_fx/gpu_field_compute.gd:8-13,228-243` — exactly matches
  the std140 block in `assets/vfx/shaders/compute/neon_storm.glsl:18-27`. 320 is a
  multiple of 16, so the block alignment is valid.
- `local_size_x = 64` (`neon_storm.glsl:4`) matches `WORKGROUP_SIZE = 64`
  (`gpu_field_compute.gd:5`). Dispatch is `ceil(capacity / 64)`
  (`gpu_field_compute.gd:105`): 1,024 groups at the default 65,536 motes, well
  below the Vulkan minimum max group count (65,535 per axis). There is a bounds
  check at `neon_storm.glsl:49` and a pixel-bounds check in `splat`
  (`neon_storm.glsl:42`).
- Every RID is freed (`gpu_field_compute.gd:112-144`): uniform set before the
  buffers/texture it references, pipeline before shader, texture RID cleared on
  the `Texture2DRD` first (`:114-115`). Failure paths call `_fail()` ->
  `shutdown()` (`:246-249`), so partially created resources are freed.
- `compute_list_end()` (`:107`) precedes any reuse; there is only one dispatch per
  list, so no intra-list barrier is needed. There is no explicit `rd.barrier()`;
  RD's automatic resource tracking is expected to cover clear -> compute and
  compute -> canvas sampling, but this is not proven here (see S5/S6).

No API-level blocker was found. The one caveat is main-device thread affinity:
`RenderingServer.get_rendering_device()` (`:41`) is the renderer's device, and the
dispatch is submitted from `_process` on the main thread every frame, with no
`RenderingServer.call_on_render_thread()` and no `sync()`. The project does not
override `rendering/driver/threads/thread_model` (4.8 default is 1), so this needs
to be proven on the T4. It is the highest-risk unproven item.

## 2. GLSL, std430/std140, workgroup, bounds

- Bindings match the uniform set exactly: positions (0, std430 vec2), velocities
  (1, std430 vec2), depths (2, std430 float, readonly), params (3, std140),
  output image (4, rgba16f, writeonly) — `neon_storm.glsl:6-29`.
- std430 `vec2 data[]` has an 8-byte stride, matching `PackedVector2Array`;
  `float data[]` is 4 bytes, matching `PackedFloat32Array`; the CPU-side
  initialization is the same shape (`gpu_field_compute.gd:162-179`). The image
  format qualifier `rgba16f` matches `DATA_FORMAT_R16G16B16A16_SFLOAT`.
- Workgroup and bounds are correct (see §1.2). Motes beyond `mote_count` return
  before any buffer/image access (`neon_storm.glsl:48-51`).
- The shader's wrapping writes `p.x = field.x + field.z` (and the y equivalent) on
  the left/top wrap (`neon_storm.glsl:71-84`). That is the exclusive far edge, so
  one frame's splat can land at `pixel == size`, which `splat` rejects. The CPU
  backend uses the same exclusive `FIELD.end`, but draws a quad at that point; the
  GPU has one invisible frame at the wrap edge. Cosmetic nit.
- GLSL uses `imageStore` with no atomics, so many invocations writing the same
  pixel produce an order-dependent (undefined-value) result rather than additive
  accumulation. The shader is self-consistent, but this is a visual difference from
  the CPU backend (S7).

## 3. CPU fallback guards

Guards are correct:

- `GpuField.gpu_supported()` short-circuits on the rendering method before touching
  the device (`src/gpu_fx/gpu_field.gd:33-36`), so Compatibility and headless never
  call `get_rendering_device()`.
- `GpuField._ready` selects GPU only when `gpu_supported()` and `_init_gpu()`
  succeed; otherwise it initializes the existing CPU backend (`:47-50`).
- `GpuFieldCompute.initialize` independently re-checks method and headless and
  returns before creating anything (`gpu_field_compute.gd:38-43`).
- Runtime dispatch, impulse and status branches all check `backend`/`_compute`
  (`gpu_field.gd:60-91,136-143`); `_exit_tree` checks `_compute != null`
  (`:54-57`). The CPU path (packed arrays, MultiMesh, additive material) is intact
  (`:111-179`).
- `tests/gpu_fx/test_gpu_field.gd` 3/3 and
  `test_falls_back_to_cpu_without_rendering_device` pass in the headless suite.

Caveat: `gpu_implemented()` is simply `gpu_supported()`
(`gpu_field.gd:39-40`), so if a real GPU passes the support check but pipeline or
texture initialization fails, status reports `gpu_implemented: true` with
`backend: CPU`. That is arguably capability reporting, but it is confusing in the
T4 JSON and the status test cannot catch it (S4).

## 4. Impulse semantics vs the CPU backend

The core formula is identical:

- CPU: `k = (1 - l2/r2) * strength * 420 * (0.5 + depth)` when
  `0.01 < l2 < r2` (`gpu_field.gd:85-91`).
- GPU: the same expression (`neon_storm.glsl:55-64`), same units, same radius,
  same depth range from the same seed-99 initialization (`gpu_field_compute.gd:168-176`).
- Both damp with `max(0, 1 - dt * 2.5)` and add
  `drift = (-60 * (0.3 + depth * 2.2), 0)` before integration with `dt`
  (`gpu_field.gd:147-151`; `neon_storm.glsl:65-68`). Both wrap on all four edges.
- Frame timing is the same `_process` delta clamped to 0.05
  (`gpu_field.gd:136-137`); the GPU applies batched impulses before the same damping
  step (`gpu_field_compute.gd:85-109`), which matches a CPU impulse applied before
  `advance`.

Real differences, all cosmetic or explicitly allowed:

- The GPU batches at most 16 impulses per frame and queues 256
  (`gpu_field_compute.gd:6-7,88-109`); the CPU applies every impulse immediately
  (`gpu_field.gd:80-91`). On a frame with >16 impulses the surplus is applied on
  later frames and is damped in the meantime. This matches contract item 4 (16 per
  frame) but means parity is only for <=16 impulses per frame.
- On wrap, the GPU picks the new y with a frame/index hash
  (`neon_storm.glsl:71-73`); the CPU uses its seeded RNG
  (`gpu_field.gd:152-154`). Cosmetic.
- Heat: CPU uses `length(drift + v)` (`gpu_field.gd:162`), GPU uses `length(v)`
  (`neon_storm.glsl:91`). At rest the GPU motes are cooler/dimmer.
- Drawing: CPU draws a 2-5.5 px stretched quad per mote with additive blending
  (`gpu_field.gd:163-179` and `:128-131`); the GPU draws 1-px points along up to 10
  steps and overwrites the pixel (`neon_storm.glsl:91-106`). The GPU field will look
  sparser and dimmer than the CPU field. This is the main visual-parity risk for
  the T4 captures.

`test_impulse_semantics_match_cpu` checks the formula at `dt = 0`, which isolates
the impulse but does not check damping, drift, wrap, >16 batching, or the pending
ring.

## 5. Bench

What is right:

- It parses `--count`/`--seconds`, clamps the count to at least 50,000, sets a
  1920x1080 window, warms up 60 frames, applies one impulse per frame, collects
  `FrameStats` summaries for frame delta, CPU frame setup and GPU render time, and
  writes `captures/gpu_bench.json` (`tools/gpu_bench.gd:3-90`).
- `/captures/` is gitignored (`.gitignore`), and no capture/JSON is in the change.

What is wrong or risky:

- `RenderingServer.viewport_get_measured_render_time_gpu()` is read
  (`gpu_bench.gd:40,74`) but the bench never calls
  `RenderingServer.viewport_set_measure_render_time(viewport, true)`. In 4.8 that
  measurement is off by default, so both `render_time_gpu` summaries and
  `render_time_gpu_ms` will be 0.0 on the T4. That fails contract step 6's "plus the
  GPU frame time" evidence and can look like a perfect result (S2).
- The pass metric is `delta * 1000` (`gpu_bench.gd:38`), while the project enables
  vsync (`project.godot:29`). On a 60 Hz T4 display the p95 is pinned near 16.67 ms
  whenever the game holds 60 fps, so it proves the end-to-end budget but not the
  compute cost or headroom. Disable vsync (or record both and state which is the
  pass metric) before claiming the GPU path's cost (S3).
- The Compatibility fallback run writes the same `captures/gpu_bench.json`
  (`gpu_bench.gd:3,82`), so it overwrites the GPU evidence. Copy the GPU JSON first,
  or make the filename backend-specific (S8).
- `--count` has no upper bound (`gpu_bench.gd:50-52`). A large value can exceed
  storage-buffer/workgroup limits and crash instead of falling back; clamp it (nit).
- The bench never calls `FrameStats.within_budget()` and never exits non-zero on a
  p95 miss; the JSON is the only verdict (nit).
- 60 warmup frames do cover pipeline creation, which is good.

## 6. The three named tests

Files and names match the BACKLOG contract (`test_falls_back_to_cpu_without_rendering_device`,
`test_impulse_semantics_match_cpu`, `test_status_reports_backend`) but the file is
`tests/gpu_fx/test_neon_storm.gd`, while ARCHITECTURE §10 names
`tests/gpu_fx/test_gpu_field_compute.gd` (`ARCHITECTURE.md:492`). Nit.

- `test_falls_back_to_cpu_without_rendering_device` (`test_neon_storm.gd:4-13`) is
  non-vacuous in CI: it asserts CPU backend, 1,200 capacity/live, `gpu_implemented`
  false, and no `_compute`. It pends on a GPU machine, so it never tests fallback
  there.
- `test_impulse_semantics_match_cpu` (`:16-48`) does real readback and compares every
  mote to the CPU formula. Good, but test-only readback and `dt = 0` (see §4); it
  cannot run under `tools/run_tests.sh`, which hardcodes `--headless`
  (`tools/run_tests.sh` line that invokes `-s addons/gut/gut_cmdln.gd`), so it will
  still pend on the T4 unless Kyle runs GUT with a display. There is no documented
  non-headless command (S4).
- `test_status_reports_backend` (`:51-65`) is the weakest. On headless it mostly
  compares `get_status()` fields to the same getters (tautological). On a GPU it
  branches on `field.backend` and only then checks capacity/texture; it never asserts
  that a supported device actually selected GPU. If `_init_gpu()` fails, the test
  takes the CPU branch and passes. It cannot catch the failure the ticket most cares
  about (S4).

Nothing is outright vacuous, but the GPU branch of `test_status_reports_backend` is
close, and no test asserts `backend == GPU` when `GpuField.gpu_supported()` is true.

## 7. Is the UNVERIFIED list complete?

`docs/progress/VFX-15.md:45-69` covers driver compilation, pipeline creation,
uploads, std140 layout, RGBA16F writes, clear, dispatch bounds, Texture2DRD
sampling, render-thread ordering/barriers/cleanup, appearance, hardware parity,
sustained load/16 impulses/mobile, the bench, and the captures. That is a good list.
It is missing things that are knowable by reading:

- The GPU render-time measurement is not enabled (§5, S2).
- The documented test runner is headless, so the parity test will pend even on the
  T4 unless invoked differently (§6, S4).
- Vsync makes the delta-based p95 a 60 Hz pass/fail rather than a cost measurement
  (§5, S3).
- Main-RD access from `_process` under the default render thread model is not named
  as a specific API/thread-safety risk (S1).
- The params buffer is single-buffered: `buffer_update` rewrites it while the
  previous frame's dispatch may still be reading it; RD barriers should serialize
  it but may stall (S6).
- `gpu_implemented()` true on a failed init (S4/S9).
- No test for >16 impulses, pending-ring overflow, or wrap parity (nit).
- The Compatibility bench overwrites the GPU JSON (S8).
- A large `--count` can exceed device limits (nit).

Other things that could break on a real GPU, beyond the list: device loss or window
recreation with a live `Texture2DRD`; shutdown ordering while a canvas sample is in
flight; a driver rejecting RGBA16F storage images or the `CAN_COPY_TO` usage; a
uniform-buffer update while bound (torn impulses); pipeline compilation hitches on
the first frame; and scissor/viewport mismatches between the 1360x800 texture and
the 1080p canvas.

## Findings

| ID | Severity | Finding | Evidence |
|---|---|---|---|
| S1 | should-fix (verify) | Main-RD compute submitted from `_process` with no render-thread handoff or sync; project leaves the default thread model. Highest-risk unproven item. | `src/gpu_fx/gpu_field_compute.gd:41,100-107`; no `call_on_render_thread` in `src/gpu_fx`; `project.godot` has no thread-model override |
| S2 | should-fix | GPU render time is always 0: measurement never enabled. Contract step 6 evidence is missing. | `tools/gpu_bench.gd:40,74`; no `viewport_set_measure_render_time` anywhere |
| S3 | should-fix | Pass metric is vsync-limited frame delta, not render cost; p95 can sit at 16.7 with headroom. | `tools/gpu_bench.gd:38`; `project.godot:29` |
| S4 | should-fix | Status test cannot fail when GPU is supported but init fails; parity test cannot run via the headless test runner; no test asserts `backend == GPU` under a device. | `tests/gpu_fx/test_neon_storm.gd:51-65`; `tools/run_tests.sh` (`--headless`) |
| S5 | should-fix | No explicit barrier between clear, compute and canvas sampling; no render-thread validation. RD tracking is expected to cover it, but it is unproven. | `src/gpu_fx/gpu_field_compute.gd:101-107`; no `barrier(` in `src/gpu_fx` |
| S6 | should-fix | Uniform params buffer is single-buffered and rewritten every frame while the previous dispatch may read it; possible stalls/torn impulses. | `src/gpu_fx/gpu_field_compute.gd:100` |
| S7 | should-fix | Visual parity: 1-px overwrite splats vs CPU 2-5.5 px additive quads; heat ignores drift. Will look dimmer/sparser. | `neon_storm.glsl:91-106,43`; `gpu_field.gd:128-131,162-179` |
| S8 | should-fix | Compatibility bench run overwrites the GPU `captures/gpu_bench.json`. | `tools/gpu_bench.gd:3,82` |
| S9 | nit | `gpu_implemented()` is capability-only; failed init still reports true with backend CPU. | `src/gpu_fx/gpu_field.gd:39-40` |
| N1 | nit | Test file name differs from ARCHITECTURE §10. | `ARCHITECTURE.md:492`; `tests/gpu_fx/test_neon_storm.gd` |
| N2 | nit | Existing test message still says the compute path is a stub. | `tests/gpu_fx/test_gpu_field.gd:9` |
| N3 | nit | Early `initialize` failures leave `initialization_error` empty, so the fallback warning is blank. | `src/gpu_fx/gpu_field_compute.gd:38-43`; `gpu_field.gd:97` |
| N4 | nit | No upper bound on `--count`; no device-limit check. | `tools/gpu_bench.gd:50-52`; `gpu_field_compute.gd:105` |
| N5 | nit | No test for >16 impulses, pending-ring overflow, damping, drift or wrap parity. | `test_neon_storm.gd:36` |
| N6 | nit | Progress note's suite counts are stale against current main (181/705 vs 213/807). | `docs/progress/VFX-15.md:40-42` |
| N7 | nit | Shader `.import` is generated rather than in the change; fresh checkouts need the import pass (it works). | `assets/vfx/shaders/compute/neon_storm.glsl`; import verified headless |
| B1 | blocker | None proven by reading. The API, layout, bounds, RID lifetime and fallback guards are correct; the shader compiles to 10,792 bytes of compute SPIR-V. | see §1-§3 |

## Verdict

**Fix first, then the T4 run.** No API-level blocker was found in the compute code:
the 4.8 calls, std140/std430 layout, 64-thread dispatch, bounds checks, RID freeing
and CPU/Compatibility guards are correct, and the shader compiles headless. But the
T4 run is the only place the GPU path can be proven, and the current bench/test
harness would produce incomplete evidence: the GPU timing is 0 (S2), the pass metric
is vsync-limited (S3), the parity test will pend even on the T4 under the documented
runner (S4), and the Compatibility run overwrites the GPU JSON (S8). Fix those four
small, GPU-free items first; then run T4 once. S1 (main-RD thread affinity) and S5/S7
are the things the T4 run itself must prove or disprove.

## T4 checklist (short)

1. Confirm the T4 and Vulkan, and use the pinned 4.8 build; run the import pass.
2. Bench at 1080p, 50,000 motes, 20 s: confirm `backend: GPU`,
   `gpu_implemented: true`, `capacity >= 50000`, and no Vulkan validation errors or
   crashes. Check `render_time_gpu_ms` is non-zero after S2 is fixed.
3. Read the JSON: p95 <= 16.7 ms; record whether vsync was on; keep a copy before the
   Compatibility run.
4. Run `test_neon_storm.gd` **with a display** (not `tools/run_tests.sh`, which is
   `--headless`) and confirm `test_impulse_semantics_match_cpu` is not pending.
5. Run the same bench with `--rendering-method gl_compatibility`: it must report
   `backend: CPU` with no errors, and must not overwrite the saved GPU JSON.
6. Film 1080p GPU and Compatibility CPU runs from the same seed; compare the Storm
   for coverage, brightness, streaks, heat, wrap seams and the expected
   dimmer/sparser GPU look (S7).
7. Watch the first ~120 frames and a 20 s steady run for pipeline hitch, uniform
   stalls, device loss and cleanup errors at quit.
8. Exercise >16 impulses in one frame (boss fight) and the 256-entry ring; confirm no
   dropped/exploded state and no perf cliff.
9. On exit, confirm no RID/resource-leak errors from the GPU field.
10. Only then attach `captures/gpu_bench.json` and both captures to the PR.

## Test run (this sandbox)

`timeout 900 tools/run_tests.sh` (headless, 4.8-stable):

- 213 scripts, **807 tests**, **806 passing**, **1 pending**
  (`test_impulse_semantics_match_cpu`, no `RenderingDevice`), 18,740 assertions,
  129.689 s.
- `tests/gpu_fx/test_gpu_field.gd`: 3/3.
- `tests/gpu_fx/test_neon_storm.gd`: 2/3 (the expected pending).
- The runner also emitted exit-time ObjectDB/resource warnings; they are not
  attributed to VFX-15 here, and the results summary is green.

## Tokens used

Estimated from this session's context and outputs: **~55,000 tokens** (the runtime
does not expose an exact counter; this is an estimate).
