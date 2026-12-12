# GORE-5: boss gore bursts

## Status: done

Boss gore for the blood level. Cosmetic only: the new handlers gate on
`GoreSystem.active()`, scale on `GoreSystem.scale()`, use the system's own
`RandomNumberGenerator` and never touch gameplay, the gameplay RNG or the
`GoreParticles` budgets.

## Files

- `src/vfx/gore/gore_system.gd` (edited)
- `tests/vfx/test_gore_boss_burst.gd` (new, plus its Godot-generated `.uid`)
- `docs/progress/GORE-5.md` (this note)

## What changed

- `EventBus.boss_defeated` now starts a staggered eruption at the boss
  position: `BOSS_BURST_WAVES = 5` bursts one `BOSS_BURST_STEP = 0.2 s` apart
  (~1 s total), each spawning scaled droplets and gibs. The final live gib
  count reaches `GoreParticles.gib_budget()` (the maximum) while the pool's
  oldest-first policy keeps both budgets intact.
- The first wave also drops `BOSS_DECALS` scaled decals through the existing
  `GoreDecals` child's public `spawn_decal()` when that child exists.
- `EventBus.boss_phase_changed` emits a strong scaled spurt (droplets plus a
  few gibs) at the last boss position seen from `boss_defeated` or
  `enemy_damaged`, or at the screen centre-right (`BOSS_FALLBACK_X = 0.72`)
  when no position is known yet.
- A small `advance(dt)` method drives the wave schedule from `_process`; it is
  public so the contract tests can step the burst without waiting on wall time.
- `_exit_tree()` now disconnects every handler it connected. A level change
  cancels any pending boss waves along with the existing pool clear.
- All counts, speeds, lifetimes, sizes and the fallback X are `const`s at the
  top of `gore_system.gd`.

## Tests

`tests/vfx/test_gore_boss_burst.gd` has exactly the named contract tests:

- `test_boss_defeat_spawns_a_huge_burst`
- `test_boss_phase_change_spurts_blood`
- `test_boss_burst_respects_budgets_and_intensity`
- `test_no_boss_gore_outside_the_blood_level`

They cover the immediate first wave, the staggered waves reaching the maximum
gib budget, decals from the `GoreDecals` child, the phase-change spurt with and
without a known boss position, both noise gates (no `blood` role and intensity
zero), budget ceilings, and lower intensity producing fewer droplets.

## Test results observed

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_gore_boss_burst.gd`
  - 1 script, 4 tests, 4 passing, 23 asserts.
- Autopilot seeds 0..7: `tests/player/test_autopilot_v2.gd`
  - 3 tests, 3 passing, 12 asserts.
- Seed-7 weapon draft sim: `tests/sim/test_run_sim.gd`
  - 3 tests, 3 passing, 7 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 146 scripts, 546 tests, 546 passing, 13030 asserts. Exits 0.

The full-suite exit still prints the pre-existing "7 resources still in use at
exit" warning; no test failed.

## Assumptions

- The blood level is represented by a `VfxTintProfile` with `blood` /
  `blood_dark` roles via `VFX.use_tint`, the same fixture the GORE-1 tests use,
  so the tests do not depend on level data beyond the existing gate.
- "Big decals" uses the public `GoreDecals.spawn_decal()` API; decal size stays
  owned by `gore_decals.gd`, which is outside this ticket's lease.
- The first Godot import generated untracked `*.import` files under `assets/`;
  they are engine artifacts, not source edits, and do not appear in
  `git diff HEAD`.
- No existing test was edited, skipped or weakened.
