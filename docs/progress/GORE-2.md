# GORE-2: decals, ceiling drips and the damage vignette

Status: done, uncommitted as requested.

## Done

- `src/vfx/gore/gore_decals.gd`: persistent splatter decals on the scrolling
  ground plus a few pinned to the screen edges. World splats drift left at the
  track scroll speed (95 px/s, the level 3 stage speed), and all decals fade
  out over 6-10 s. The pool is capped at `MAX_DECALS (64) * GoreSystem.scale()`
  and the oldest splat is removed first when the cap shrinks or a burst
  overflows it. One `MultiMeshInstance2D` draw; per-instance seed and wetness
  travel in the MultiMesh custom data.
- `src/vfx/gore/shaders/gore_decal.gdshader`: fbm-noise splat mask with a
  secondary lobe and a wet highlight that dries over two seconds.
- `src/vfx/gore/gore_drips.gd`: ceiling drops that form slowly, stretch, fall
  under gravity and splash into `GoreSystem.particles`. Rate is 1 drop/s at
  full intensity (scaled by `GoreSystem.scale()`), drawn with `_draw` lines and
  a tip bead. `splash_count()` exposes the cosmetic splashes for tests/F9 work.
- `src/vfx/gore/gore_vignette.gd` + `gore_vignette.gdshader`: screen-edge
  blood vignette on `shield_hit` / `player_died`, pulsing in with a short
  oscillation and draining over `DRAIN_TIME = 1.2 s`. Reduced motion lowers the
  peak (`0.4` vs `0.85`) and sets the pulse amplitude to zero.
- `tests/vfx/test_gore_decals.gd`: the five named contract tests.

All three layers call `GoreSystem.active()` / `GoreSystem.scale()`; none of
them consume the gameplay RNG (each owns a `RandomNumberGenerator`), and none
change gameplay, collision, timing or the seeded sims. Drips feed
`GoreParticles`, so their droplets are already part of the F9 gore/particle
totals.

## Tests run

| Command | Result |
|---|---|
| `timeout 300 tools/run_tests.sh -gselect=test_gore_decals.gd` | 5/5 passed, 28 asserts |
| `timeout 170 godot ... -gtest=res://tests/player/test_autopilot_v2.gd -gexit` | 3/3 passed, seeds 0..7 win |
| `timeout 170 godot ... -gtest=res://tests/sim/test_run_sim.gd -gexit` | 3/3 passed, seed-7 draft wins |
| `timeout 900 tools/run_tests.sh` | 130 scripts, 474/474 tests, 11700 asserts |

The full suite still prints the project's existing end-of-run ObjectDB and
resource-cleanup warnings; every test is green.

## Assumptions / wiring left

- `src/vfx/gore/gore_system.gd`, `src/core/main.tscn` and the F9 overlay are
  outside this ticket's lease, so the three new nodes are not added to the
  running scene here. Integration only needs to add them as children of the
  `Gore` node (or next to it):
  `GoreDecals.new()`, `GoreDrips.new()`, `GoreVignette.new()`. The tests add
  them directly.
- Decals use a 95 px/s fallback scroll speed because the gore node has no
  reference to `TrackRuntime`; the level 3 stages scroll at 95 px/s. If a later
  ticket exposes the live track speed, wire it into `GoreDecals.scroll_speed`.
- Decals are placed on a ground line near the bottom of the 1280x720 playfield
  (there is no per-position terrain lookup in this ticket); edge splats stay
  fixed to the screen because they are presentation, not world geometry.
- Godot's import pass created `.import` files under `assets/level1` and
  `assets/level2`; they were removed again. The `.gd.uid` files for the four new
  scripts are kept. The two shaders load by `res://` path, so their generated
  `.gdshader.uid` files were not kept (they are outside the listed
  deliverables and regenerate on import).
