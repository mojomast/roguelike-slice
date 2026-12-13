# MOD-L45 - Toon and biomech sector modifiers

## Done

Added six data-only sector modifiers under `data/modifiers/`, following the
existing `ModifierDef` format and using only keys already in `RuleSet.DEFAULTS`.
No code, no existing modifier, pressure or upgrade data was changed.

| File | Flavour | Effects | Score |
|---|---|---|---|
| `ink_rush.tres` | toon (ink) | `fire_rate_mult` 1.2, `damage_mult` 0.85, `bullet_speed_mult` 1.1 | x1.15 |
| `cel_shade.tres` | toon (cel-shading) | `shield_hits` +1, `hitbox_mult` 1.2, `rank_rate` 1.1 | x1.2 |
| `comic_panic.tres` | toon (comic panels) | `capsule_drop_bonus` +0.2, `bullet_speed_mult` 1.15 | x1.15 |
| `hive_mind.tres` | biomech (hive) | `damage_mult` 1.25, `fire_rate_mult` 0.85, `rank_rate` 1.1 | x1.25 |
| `forge_heat.tres` | biomech (forge) | `damage_mult` 1.3, `hitbox_mult` 1.2 | x1.3 |
| `steam_pressure.tres` | biomech (steam) | `speed_bonus` +1, `bullet_speed_mult` 1.12 | x1.2 |

Each is a real trade-off: a benefit paired with a cost. Every one is net harder,
so each carries `score_mult > 1.0`. Descriptions follow the existing
`Effect  ·  Score xN` style and every def has a distinct colour.

New test `tests/run/test_modifiers_l45.gd` (with its generated `.uid`) pins:

- `test_new_modifier_ids_are_unique_and_loadable` - all six ids are unique and
  load from `data/modifiers`, and the preloaded resource is the shipped one.
- `test_new_modifiers_use_only_known_rule_keys` - every effect key exists in
  `RuleSet.DEFAULTS`, plus a benefit/cost and `score_mult > 1.0` check.
- `test_new_modifiers_have_text_and_colour` - id/name/description present,
  description keeps the `Score x` style, colour is visible.

## Test results

- Named file: `tools/run_tests.sh -gselect=test_modifiers_l45.gd`
  -> 1 script, 3 tests, 3 passing, 89 asserts, all passed.
- Whole suite: `tools/run_tests.sh`
  -> 262 scripts, 1066 tests, 1065 passing, 1 pending (`test_neon_storm.gd::
  test_impulse_semantics_match_cpu`, "RenderingDevice is not available", a
  pre-existing headless-GPU skip), 39885 asserts. Exit code 0.

No existing test pinned the modifier count or a specific seeded pick, so none
had to be edited or trimmed. `test_sector_modifiers.gd` only requires the
original three ids and a 35-65% assignment ratio; both still hold.

## Assumptions

- New modifier ids intentionally equal their file names. `hive_mind` also
  exists as an upgrade id, but upgrades and modifiers are separate namespaces
  and no test checks uniqueness across them.
- Net-harder reasoning is by direction of the trade-off (e.g. `ink_rush`'s
  +20% fire rate against -15% damage is roughly break-even damage per second,
  while enemy bullets are 10% faster), which is why its `score_mult` is modest.

## Left

- Nothing outstanding. Changes are uncommitted.
