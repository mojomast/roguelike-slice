# GORE-1: core blood VFX

Status: done, uncommitted as requested.

## Done

- `src/core/settings.gd`: added `gore_intensity` (int 0..3, default 3), clamped
  setter that emits `changed`, and save/load round-trip under the existing
  settings section.
- `src/vfx/gore/gore_system.gd`: `GoreSystem` node with the shared static gate
  (`active()`, `scale()`, `active_tint()`, `stats()`). Listens to
  `enemy_damaged`, `enemy_destroyed`, `shield_hit`, `player_died` and
  `level_changed`. Hit = small directional spray, death = bigger spray + 3-8
  gibs, player damage = short burst at the ship. Cosmetic RNG only.
- `src/vfx/gore/gore_particles.gd`: pooled CPU store for droplets and gibs in
  packed arrays, drawn by one `MultiMeshInstance2D` batch. Hard caps are 1500
  droplets and 48 gibs at scale 1, scaled by `GoreSystem.scale()`; full pools
  drop the oldest entry first. Gravity, fade and gib tumble are data consts at
  the top.
- `src/vfx/debug/vfx_overlay.gd`: `Gore` line with live droplets and gibs vs
  their current budgets; gore counts are added to the overlay particle totals.
  Shows `Gore: n/a` when no GoreSystem node exists.
- `docs/GORE.md`: gate, budgets, event hooks, wiring note and how decals,
  drips, vignette and the fluid shader plug in.
- `tests/vfx/test_gore_system.gd`: the six named contract tests.

## Tests run

| Command | Result |
|---|---|
| `timeout 600 tools/run_tests.sh -gselect=test_gore_system.gd` | 6/6 passed, 43 asserts |
| `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd -gexit` | 3/3 passed (seeds 0..7 win) |
| `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/sim/test_run_sim.gd -gexit` | 3/3 passed (seed-7 draft wins) |
| `timeout 900 tools/run_tests.sh` | 128 scripts, 463/463 tests passed, 11391 asserts |

The full suite exits with the project's existing end-of-run ObjectDB/resource
cleanup warnings; every test is green.

## Assumptions / wiring left

- No `data/levels/level_3.tres` or level_3 tint exists in this checkout, and
  `data/` is outside this ticket's lease. The gate is implemented against
  `LevelLibrary.current().vfx_tint` (falling back to `VfxBus.tint`), and the
  tests build a synthetic blood tint / level. The level_3 data ticket must add
  `&"blood"` and `&"blood_dark"` to its `VfxTintProfile.color_roles`; until
  then gore correctly stays off on every shipped level.
- `src/core/main.tscn` and `src/vfx/vfx_bus.gd` are outside the lease, so the
  GoreSystem node is not added to the main scene here. Add one `GoreSystem`
  child under `Main` (or the VFX autoload) at integration time; the tests add
  the node themselves. `docs/GORE.md` records this.
- `enemy_damaged`/`enemy_destroyed` carry no shot direction, so the hit spray
  uses a fixed rightward axis (the player fires right) with a narrow fan; death
  and player bursts spray all around.
- Running the Godot import pass created untracked `.import` files under
  `assets/level1` and `assets/level2`; they were removed again so the diff
  touches only the assigned files. The `.uid` files for the three new `.gd`
  files are kept in the diff.
