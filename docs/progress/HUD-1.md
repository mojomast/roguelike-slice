# HUD-1 BloodMeter progress

## Done

- Added `src/ui/blood_meter.gd`, a self-contained code-built `BloodMeter` control.
- `set_summary(summary)` accepts the GoreStats-style `{blood_litres, gibs}` dictionary.
- The meter is hidden while no blood has been spilled, shows crimson neon styling when visible, and exposes `fill()`.
- Added `tests/ui/test_blood_meter.gd` with the three contract tests.

## Test results

Targeted: `timeout 600 tools/run_tests.sh -gselect=test_blood_meter.gd` — 1 script, 3 tests, 3 passing, 10 asserts.

Full suite: `timeout 900 tools/run_tests.sh` — 167 scripts, 663 tests, 663 passing, 15,214 asserts. Godot reported pre-existing shutdown object/resource leak warnings after the passing run.

## Left

- None for HUD-1. The widget is not added to any scene, per the ticket.

## Assumptions

- `src/run/gore_stats.gd` is absent in this checkout, so the implementation uses only the ticket's dictionary contract.
- Text formatting is fixed at two decimal places, matching the ticket example (`1.25 L  12 gibs`).
