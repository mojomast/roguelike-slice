# MOD-L1 — six neon sector modifiers (data only)

## Done

- Added six data-only `ModifierDef` resources under `data/modifiers/`; no code,
  existing modifier, pressure or upgrade data changed:
  - `synthwave` — wider laser (+30%), slower fire (-10%), Score x0.95
  - `laser_grid` — bouncing shots (+1 bounce), slower ship (-1 speed), Score x0.95
  - `chrome_rush` — faster ship (+1 speed), one less shield hit, Score x1.1
  - `arcade_mode` — more capsules (+0.12 drop bonus), faster enemy bullets (+15%), Score x1.15
  - `pulse_drive` — faster fire (+15%), faster rank (+15%), Score x1.2
  - `neon_haze` — stronger capsule magnet (+60 px), weaker shots (-10% damage), Score x0.95
- Every effect key exists in `RuleSet.DEFAULTS`; every modifier is a trade-off
  (at least one helpful effect and one harmful effect); `score_mult` exceeds 1.0
  only for the three net-harder modifiers.
- Added `tests/run/test_modifiers_l1.gd` (with its Godot-created `.uid`) with
  exactly the ticket's three test functions:
  - `test_new_modifier_ids_are_unique_and_loadable`
  - `test_new_modifiers_use_only_known_rule_keys` (also checks trade-off shape
    and that score > x1.0 implies a real cost)
  - `test_new_modifiers_have_text_and_colour` (name/description present,
    description follows the `Effect  ·  Score xN` style, colour opaque)

## Test results

- `tools/run_tests.sh -gselect=test_modifiers_l1.gd`: 3/3 tests passed,
  114 asserts.
- `tools/run_tests.sh` (whole suite): 267 scripts, 1100 tests,
  1099 passing, 1 pending (`tests/gpu_fx/test_neon_storm.gd` — RenderingDevice
  unavailable headless), 42494 asserts.
- No existing test pinned the modifier count or a seeded pick strongly enough to
  break, so all six new modifiers ship. `test_sector_modifiers.gd` only checks
  `load_all().size() >= 3`, unique ids, existing rule keys, and the ~50%
  assignment ratio across 40 seeds, which still holds.

## Left

- Nothing in this ticket's scope.

## Assumptions

- `score_mult` below 1.0 is used for modifiers whose player benefit outweighs
  the cost, matching the shipped `gold_rush` (x0.8) convention. Descriptions
  keep the existing two-space `  ·  ` separator.
- The first test run imported the project; Godot generated many untracked
  `assets/**/*.import` files and unrelated `.uid` files. They are not part of
  this ticket and are left untouched (untracked, so outside `git diff HEAD`).
