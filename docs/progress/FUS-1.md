# FUS-1 progress

## Done
- Added four data-only fusion recipes for previously empty essence pairs:
  - `needle_storm` (kinetic + pierce) — NEEDLE STORM
  - `hemo_pulse` (wave + blast) — HEMO PULSE, crimson
  - `shrapnel_tide` (split + wave) — SHRAPNEL TIDE
  - `arc_lancer` (beam + arc) — ARC LANCER
- All follow `boomstick.tres` field-for-field: potency 1.25–1.4, fire rate
  1.0–1.15, recursion 0, overload false, priority 0, default `fusion_aura` /
  `fusion_ignite` VFX ids only.
- Added `tests/weapons/test_fusion_recipes_b32.gd` with the three named tests.
- Godot generated `tests/weapons/test_fusion_recipes_b32.gd.uid`.

## Test results
- `tools/run_tests.sh -gselect=test_fusion_recipes_b32.gd`: 3/3 passed, 110 asserts.
- `tests/player/test_autopilot_v2.gd`: 3/3 passed, 12 asserts (seeds 0..7).
- `tests/sim/test_run_sim.gd`: 3/3 passed, 7 asserts (seed-7 weapon draft).
- Full suite: `timeout 900 tools/run_tests.sh` — 138 scripts, 517/517 tests
  passed, 12602 asserts.

## Left / assumptions
- None outstanding. No code paths touched; only data + tests + this note.
- The recipe pairs were checked against every shipped recipe: no pair was
  already claimed, so resolution stays stable for existing recipes.

## Constraints honoured
- Existing tests, sims, autopilot and waves untouched.
- No committed changes; diff left uncommitted for the launcher.
