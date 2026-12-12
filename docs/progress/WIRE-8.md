# WIRE-8: BloodMeter on the in-game HUD

## What is done

- `src/ui/hud.gd` now builds a `BloodMeter` child (name `BloodMeter`) in code,
  anchored top-right just below the lives/sector rows (y 84, 28 px right
  margin), clear of the bottom power bar and the bottom-right fusion HUD.
- The HUD owns a private `GoreStats` child (name `GoreStats`), exactly the way
  `end_screen.gd` does: there is no shared run-level tally to inject (the end
  screen keeps its own private instance), so the HUD mirrors that pattern and
  stays entirely inside `hud.gd`. The tally only counts kills while the gore
  gate is open (`GoreSystem.active()`), so levels 1 and 2 never spill blood.
- Feeding: `refresh_blood_meter()` pushes `GoreStats.summary()` into the meter.
  It is called every `_process` (each time the HUD refreshes, per spec) and
  synchronously on `enemy_destroyed` / `boss_defeated` / `run_started` so the
  meter reacts in the same frame as the kill and tests stay deterministic.
  `GoreStats` connects to the kill signals before the HUD does (it is added
  first in `_ready`), so the tally is already updated when the HUD refreshes.
- The meter hides itself whenever `blood_litres` is zero (its own existing
  behaviour), so nothing shows on bloodless levels or after a fresh run start.
- No HUD layout or draw code changed; the meter is a self-contained child
  Control and no existing HUD test was touched.

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_hud_blood_meter.gd`:
  3/3 passed (12 asserts):
  - test_hud_has_a_blood_meter_child
  - test_blood_meter_stays_hidden_without_blood
  - test_blood_meter_shows_after_blood_is_spilled
- Full suite `timeout 900 tools/run_tests.sh`: **705/705 tests passing, exit 0**
  (includes the 3 new WIRE-8 tests; the suite had 702 before this ticket).

## What is left

- Nothing on the code side. Open polish idea for a future art ticket: the
  meter position is fixed rather than driven by `HudLayoutDef`; if a level's
  HUD art ever crowds the top-right corner, a layout field could override it.

## Assumptions

- "The GoreStats summary of the current run" — since the only existing
  instance is private to the end screen, the HUD owning a parallel private
  tally (same EventBus facts, deterministic, cosmetic-only) is the minimal
  in-lease interpretation; both tallies are byte-identical because the tally
  is a pure function of the event stream (proven by
  `tests/run/test_gore_run_stats.gd`).
- "Below the score" read as below the top-right widget rows in the default
  layout, where the spec asked the meter to sit; the score itself is top-left
  in the default layout.
