# GORE-3: fluid blood look

Status: done, uncommitted as requested.

## Done

- `src/vfx/gore/gore_fluid.gd`: `GoreFluid` (a `CanvasLayer`) renders the live
  gore droplets into a half-resolution `SubViewport` as soft additive blobs,
  then a single full-screen `blood_metaball.gdshader` pass thresholds them into
  a gooey liquid. It reads the rendered `GoreParticles` `MultiMesh` batch (never
  gameplay state) and never touches the gameplay RNG; it keeps its own cosmetic
  `RandomNumberGenerator`.
  - Shared gate: `is_fluid_active()` / `refresh()` use `GoreSystem.active()`;
    `drop_budget()` uses `GoreSystem.scale()` (0 off, 0.25/0.6/1.0).
  - Hard caps: `MAX_FLUID_DROPS = 192`, `MAX_BUFFER_WIDTH = 960`,
    `MAX_BUFFER_HEIGHT = 540`, downscale clamped to 2..4. `refresh()` is safe to
    call directly (tests/tools) without waiting for a frame.
  - Colours come from the active tint's `&"blood"` / `&"blood_dark"` roles via
    `VfxTintProfile.resolve_color_for`, falling back to the GORE-1 base colours.
  - `metaball_enabled` / `supports_metaball()` allow the compatibility renderer
    to skip the extra pass; plain `GoreParticles` droplets keep drawing on
    their own either way.
- `src/vfx/gore/shaders/blood_metaball.gdshader`: samples the low-res blob
  buffer, thresholds with a soft edge so nearby drops merge, darkens the rim,
  and adds a gradient-driven wet specular highlight. Params: `buffer_tex`,
  `blood_color`, `blood_dark`, `threshold`, `edge_softness`, `gloss`,
  `specular`, `opacity`.
- `src/vfx/gore/shaders/blood_flow.gdshader`: scrolling flow-map blood for
  rivers, pools and falls, for background / set-piece sprites. Params:
  `blood_color`, `blood_dark` (from the `&"blood"` role), `flow_dir`,
  `flow_speed`, `noise_scale`, `gloss`, `pulse_speed`, `pulse_amount`,
  `opacity`. Two fbm samples, one pass, no feedback buffers; the vein pulse is
  a travelling sine band.
- `tests/vfx/test_gore_fluid.gd`: the four named contract tests.
- `docs/progress/GORE-3.md`: this note.

## Named tests

- `test_fluid_layer_only_on_blood_level`
- `test_metaball_pass_reads_gore_particles`
- `test_flow_shader_compiles_and_has_flow_params`
- `test_fluid_stays_within_budget`

## Tests run

| Command | Result |
|---|---|
| `timeout 600 tools/run_tests.sh -gselect=test_gore_fluid.gd` | 4/4 passed, 46 asserts |
| `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd -gexit` | 3/3 passed (seeds 0..7 win) |
| `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/sim/test_run_sim.gd -gexit` | 3/3 passed (seed-7 draft wins) |
| `timeout 900 tools/run_tests.sh` | 130 scripts, 473/473 tests passed, 11718 asserts |

The full suite ends with the project's existing ObjectDB/resource cleanup
warnings; every test is green.

## Assumptions / left for integration

- Like GORE-1, no scene wiring is in this lease. Add one `GoreFluid` node under
  `Main` (or next to the `GoreSystem` node) at integration time; `GoreFluid`
  finds the live `GoreSystem` through `GoreSystem.instance()`. It is a no-op
  (invisible) anywhere the gate is closed.
- The fluid reads the `GoreParticles` `MultiMesh` that is already drawn, so it
  does not own a second particle pool and adds at most one full-screen pass
  plus the half-res blob buffer.
- Flow material users set the shader on a `Sprite2D` / set-piece and feed
  `flow_dir`, `flow_speed`, `gloss` and the `&"blood"` colour; the shader owns
  the scrolling noise and vein pulse.
- The compatibility renderer can set `metaball_enabled = false`; droplets
  remain visible through `GoreParticles`.
- Running the Godot import pass regenerated untracked `.import` files under
  `assets/level1` and `assets/level2`; they were removed again so the diff
  touches only the assigned files. The `.uid` files for the two new `.gd` files
  are kept, and the two shader `.uid` companions Godot generates for the new
  shaders are kept too (the repo tracks every `*.gdshader.uid`).
