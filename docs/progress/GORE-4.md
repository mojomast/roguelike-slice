# GORE-4: gore stress / performance guard

## Status: done

Test-only ticket. No production code changed. Adds a performance guard for the
blood level gore that drives the public API (`EventBus` hooks, `GoreParticles`,
`VfxOverlay`) only.

## Files

- `tests/vfx/test_gore_stress.gd` (new, plus its Godot-generated `.uid`)
- `docs/progress/GORE-4.md` (this note)

## What the tests cover

- `test_gore_budget_holds_under_a_kill_storm` - at intensity 3 (full blood
  level gate) emits 200 `enemy_destroyed` and 1000 `enemy_damaged` events over
  10 fixed steps, advancing the pool one step at a time. After every step it
  asserts droplets and gibs stay at or below their intensity-scaled budgets
  (1500 / 48) and the hard caps. It times each `advance(1/60)` with
  `Time.get_ticks_usec` and asserts the slowest one is under a generous
  `STEP_BUDGET_USEC = 250000` (250 ms) so a loaded CI box stays stable.
- `test_gore_scales_down_at_low_intensity` - one death at intensity 3 spawns the
  full `DEATH_DROPLETS` burst; one death at intensity 1 spawns about a quarter
  of that. The droplet and gib budgets also assert a quarter of the high values.
- `test_gore_clears_on_level_change` - live droplets and gibs are cleared by
  `EventBus.level_changed`.
- `test_overlay_gore_line_reports_counts` - the F9 overlay snapshot reports the
  `GoreSystem.stats()` droplet/gib counts, mirrors them in the top-level
  `live_gore_particles` / `live_gore_gibs` fields, and `formatted_text()`
  contains the `Gore` line with the live droplet count.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_gore_stress.gd`
  - 1 script, 4 tests, 4 passing, 58 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 130 scripts, 473 tests, 473 passing, 11730 asserts.

The suite exits 0. Its usual exit-time warnings (52 leaked ObjectDB instances,
7 resources still in use) were already present before this ticket and are not
caused by the new tests.

## Assumptions

- "Blood level" is simulated with a `VfxTintProfile` that carries the `blood`
  and `blood_dark` roles via `VFX.use_tint`, the same fixture the GORE-1 system
  tests use, so the test does not depend on level data landing.
- The kill storm fills the pools near their caps; the timing bound is a
  regression tripwire, not a micro-benchmark (250 ms is far above the observed
  sub-millisecond steps).
- No real bug found. Budgets held, level change cleared the pool, and the
  overlay counts matched the store.
