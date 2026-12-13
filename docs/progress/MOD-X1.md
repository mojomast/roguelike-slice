# MOD-X1: Six generic sector modifiers

## Done

Added six data-only `ModifierDef` resources under `data/modifiers/`. No code,
existing modifier, pressure or upgrade data was changed. Every effect uses an
existing `RuleSet.DEFAULTS` key and every modifier pairs a benefit with a cost.

| File | id | Benefit | Cost | Score |
|---|---|---|---|---|
| `fast_forward.tres` | `fast_forward` | `fire_rate_mult 1.2` | `bullet_speed_mult 1.2` | x1.3 (harder) |
| `slow_and_heavy.tres` | `slow_and_heavy` | `damage_mult 1.3` | `fire_rate_mult 0.8`, `speed_bonus -1` | x1.15 (harder) |
| `purist.tres` | `purist` | nothing but score | `capsule_drop_bonus -0.2` (no pickups) | x1.35 (harder) |
| `titan_hunt.tres` | `titan_hunt` | `score_mult 2.0` (double reward) | `damage_mult 0.5` (double enemy HP) | x2.0 (harder) |
| `tight_spreads.tres` | `tight_spreads` | `damage_mult 1.2` | `bullet_speed_mult 1.15` | x1.2 (harder) |
| `lucky_streak.tres` | `lucky_streak` | `capsule_drop_bonus 0.2`, `chain_window 0.3` | score penalty | x0.85 (easier) |

`score_mult` is above 1.0 only for the five net-harder modifiers; `lucky_streak`
is a benefit and therefore scores below 1.0, matching `gold_rush`.

Added `tests/run/test_modifiers_x1.gd` with exactly the named tests:

- `test_new_modifier_ids_are_unique_and_loadable`
- `test_new_modifiers_use_only_known_rule_keys`
- `test_new_modifiers_have_text_and_colour`

The test checks the six new ids against the full shipped set for uniqueness,
preloads and compares each resource, confirms every effect key exists in
`RuleSet.DEFAULTS`, and checks each has a display name, a `·`/`Score xN`
description and a distinct visible colour. Godot generated
`tests/run/test_modifiers_x1.gd.uid`, kept in the diff.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_modifiers_x1.gd`
  - 1 script, 3 tests, 3 passing, 0 failing, 94 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 271 scripts, 1109 tests, 1108 passing, 1 pending/risky, 0 failing, 44235
    asserts. The one pending test is the pre-existing
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available") and is unrelated to this ticket.
  - Godot printed exit-time ObjectDB/resource-in-use warnings after the green
    summary; no test failed.

## Existing tests

No existing test pins the total modifier count or a specific seeded pick hard
enough to break, so all six modifiers are kept and no existing test was edited.
`test_sector_modifiers.gd` only checks `size() >= 3` and ratio/determinism, both
of which still hold.

## Assumptions / notes

- "Double boss HP" is approximated with `damage_mult 0.5` because there is no
  boss-HP rule key; this is the closest existing field and applies to all
  enemies, so the description stays generic ("Tougher enemies").
- `speed_bonus` and `chain_window` are existing keys; the former is additive and
  accepts `-1`, the latter is additive seconds.
- The first Godot import generated untracked `assets/**/*.png.import` sidecars
  and unrelated `.uid` files outside this ticket's lease. Those generated
  out-of-lease files were removed after the test runs; only the ticket's own
  files remain changed.

## Left

- Nothing outstanding for MOD-X1.
