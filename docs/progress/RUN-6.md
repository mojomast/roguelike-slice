# RUN-6 progress: blood sector modifiers

## Done

- Added two **data-only** sector modifiers under `data/modifiers/`, using only
  existing `RuleSet.DEFAULTS` keys (no new keys, no code changes):
  - `hemorrhage.tres` — "Hemorrhage", crimson `Color(0.86, 0.08, 0.24, 1)`.
    Effects: `bullet_speed_mult 1.12`, `rank_rate 1.1`, `score_mult 1.3`.
  - `thick_blood.tres` — "Thick Blood", dark red `Color(0.45, 0.06, 0.1, 1)`.
    Effects: `bullet_speed_mult 0.8`, `damage_mult 0.9`, `score_mult 1.2`.
- Added `tests/run/test_blood_modifiers.gd` with exactly the three named tests:
  - `test_blood_modifiers_load_and_validate`
  - `test_hemorrhage_uses_existing_rule_keys`
  - `test_thick_blood_uses_existing_rule_keys`
- Godot's import pass created `tests/run/test_blood_modifiers.gd.uid`; it is kept
  for the diff. Generated untracked `assets/**/*.import` sidecars were removed
  again so only the assigned files remain changed.

## Test results (observed)

- `timeout 600 tools/run_tests.sh -gselect=test_blood_modifiers.gd`
  - 3 / 3 tests passed, 29 asserts.
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd -gexit`
  - 3 / 3 tests passed, 12 asserts, 49.4 s (seeds 0..7 all win).
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/sim/test_run_sim.gd -gexit`
  - 3 / 3 tests passed, 7 asserts, 10.1 s (seed-7 weapon draft win).
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 135 scripts, 488 tests, **487 passing, 1 failing**, 12103 / 12104 asserts.
  - The single failure is the pre-existing, read-only
    `tests/run/test_sector_modifiers.gd::test_modifier_defs_load_and_validate`:
    `[5] expected to equal [3]: all three modifier resources load` (line 15).
    Everything else, including both autopilot sims, is green.

## Blocker (existing test is read-only)

`tests/run/test_sector_modifiers.gd` hard-codes the shipped modifier count:

```gdscript
const EXPECTED_EFFECTS := {
    &"bullet_storm": {...},
    &"gold_rush": {...},
    &"heavy_armor": {...},
}
...
assert_eq(defs.size(), EXPECTED_EFFECTS.size(), "all three modifier resources load")
```

Adding the two required `data/modifiers/*.tres` files makes `ModifierDef.load_all()`
return 5, so that assertion fails. This is unavoidable while also meeting the
ticket's deliverables, and the ticket forbids editing tests outside the lease.
Per the worker rules I did **not** edit, skip or weaken that file.

Minimal fix for the owning ticket (not applied here):

```gdscript
&"hemorrhage": {"bullet_speed_mult": 1.12, "rank_rate": 1.1, "score_mult": 1.3},
&"thick_blood": {"bullet_speed_mult": 0.8, "damage_mult": 0.9, "score_mult": 1.2},
```

and update the `"all three ..."` message. No behaviour in that test changes; it
would then validate the new data too.

## Assumptions / notes

- "More aggressive enemies" for Hemorrhage is expressed through
  `bullet_speed_mult` (faster enemy bullets) plus a modest `rank_rate` bump; the
  score reward is `score_mult 1.3`.
- "Tougher enemies" for Thick Blood is expressed as lower player
  `damage_mult` (enemies survive more hits) alongside slower enemy bullets
  (`bullet_speed_mult 0.8`); score reward is `score_mult 1.2`.
- Numbers are deliberately mild so the Autopilot still wins every tested seed
  (verified above).
- Both colours have red as their dominant channel (asserted by the new test).
