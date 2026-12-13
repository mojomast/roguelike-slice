# MOD-L23 — six new data-only sector modifiers

## Done

Added six data-only `ModifierDef` resources under `data/modifiers/`. No code,
existing modifier, pressure or upgrade data changed.

Hard-surface flavoured (level 2: girders, rivets, hazard stripes):

| File | id | Effects | Score |
|---|---|---|---|
| `rivet_storm.tres` | `rivet_storm` | `bullet_speed_mult` 1.15, `damage_mult` 1.2 | x1.25 |
| `bulkhead.tres` | `bulkhead` | `shield_hits` +1, `speed_bonus` -1, `hitbox_mult` 1.2 | x1.15 |
| `hazard_lights.tres` | `hazard_lights` | `bullet_speed_mult` 1.15, `rank_rate` 1.1, `capsule_drop_bonus` +0.2 | x1.25 |

Blood flavoured (level 3: clots, plasma, marrow; ids do not collide with the
existing `bloodlust`, `clotting_time`, `hemorrhage`, `thick_blood`, `anemia`):

| File | id | Effects | Score |
|---|---|---|---|
| `clot_wall.tres` | `clot_wall` | `shield_hits` +1, `fire_rate_mult` 0.88 | x1.2 |
| `plasma_flood.tres` | `plasma_flood` | `fire_rate_mult` 1.25, `hitbox_mult` 1.2, `rank_rate` 1.1 | x1.35 |
| `marrow_drain.tres` | `marrow_drain` | `extra_lives` +1, `capsule_drop_bonus` -0.2, `damage_mult` 0.9 | x1.25 |

Every entry pairs a benefit with a cost and only pays `score_mult` > 1.0 because
the enemy-side cost dominates. Descriptions use the existing
`Effect  ·  Score xN` style and every effect key already exists in
`RuleSet.DEFAULTS`.

New test `tests/run/test_modifiers_l23.gd` with exactly the three named
functions:

- `test_new_modifier_ids_are_unique_and_loadable`
- `test_new_modifiers_use_only_known_rule_keys`
- `test_new_modifiers_have_text_and_colour`

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_modifiers_l23.gd`
  → 3/3 tests passing, 100 asserts.
- `timeout 900 tools/run_tests.sh`
  → 1081 tests: 1080 passing, 1 pending/risky
  (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`,
  "RenderingDevice is not available" — headless GPU limitation, pre-existing).
  No failures.

No existing test pinned the modifier count or a seeded pick in a way that broke,
so no new modifier had to be removed. `tests/run/test_sector_modifiers.gd`
checks the optional-assignment ratio (~0.5), which is independent of the number
of definitions and still passes.

## Assumptions / notes

- The hard-surface modifiers are not restricted to level 2 by data (modifiers
  have no level field); their flavour is thematic only, matching the existing
  blood set. `ModifierDef.assign_to_map` still assigns any definition to any
  eligible sector as before.
- `bulkhead` uses the existing `speed_bonus` integer key with -1 as its cost;
  `marrow_drain` uses `extra_lives` +1 as its benefit. Both keys are in
  `RuleSet.DEFAULTS`.
- `Godot --import` created untracked `*.import` files for pre-existing art in the
  workspace during the first test run; they are not part of this change and were
  not touched.

## Left

Nothing outstanding for this ticket.
