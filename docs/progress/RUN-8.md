# RUN-8 — Sector modifiers: Anemia and Frenzy

## Done
- Added `data/modifiers/anemia.tres`:
  - id `anemia`, "Anemia", "Fewer capsules  ·  Score x1.25".
  - Effects: `capsule_drop_bonus = -0.15` (fewer capsules, clamped by DropTable),
    `score_mult = 1.25`. Both are existing `RuleSet.DEFAULTS` keys.
- Added `data/modifiers/frenzy.tres`:
  - id `frenzy`, "Frenzy", "Faster fire on both sides  ·  Score x1.3".
  - Effects: `fire_rate_mult = 1.15` (faster player fire),
    `bullet_speed_mult = 1.12` (faster enemy bullets), `score_mult = 1.3`.
- Added `tests/run/test_modifiers_b39.gd` with exactly the three named tests:
  - `test_b39_modifiers_load_and_validate`
  - `test_anemia_uses_existing_rule_keys`
  - `test_frenzy_uses_existing_rule_keys`
- Godot created `tests/run/test_modifiers_b39.gd.uid` (`uid://y5juob4ung75`); kept it.

No code, no new rule keys, no edits outside the lease.

## Test results
- `tools/run_tests.sh -gselect=test_modifiers_b39.gd` — 3/3 tests, 24 asserts, pass.
- `godot ... -gtest=res://tests/player/test_autopilot_v2.gd` — 3/3 tests, 12 asserts,
  pass (seeds 0..7 win with the new modifiers in the pool).
- `godot ... -gtest=res://tests/sim/test_run_sim.gd` — 3/3 tests, 7 asserts, pass
  (seed-7 weapon draft run still wins).
- Full suite `timeout 900 tools/run_tests.sh` — 156 scripts, 576 tests, 576 passing,
  13812 asserts, 62.187s, all pass.

## Left
- Nothing; all deliverables are in place and unchanged tests stay green.

## Assumptions
- "Fewer pickups" is expressed as a negative additive `capsule_drop_bonus`, which
  `DropTable.roll` already clamps to `[0, 1]`, so it is a pure data change.
- "Faster player fire" uses `fire_rate_mult` (higher divides cooldown, per
  `WeaponSystem`), and "faster enemy bullets" uses `bullet_speed_mult`.
- Values were kept moderate (matching the magnitude of existing modifiers such as
  Hemorrhage) so the autopilot still clears every seed and the seed-7 draft run.
