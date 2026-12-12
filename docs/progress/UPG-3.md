# UPG-3 progress: three trade-off rule-bender cards

## Done
- Added three data-only `UpgradeDef` cards under `data/upgrades/`, each built from
  existing `RuleSet` keys (no `rule_set.gd` edits, no new keys):
  - `gamblers_bar` (Uncommon, `power`): `capsule_double_every = 2`, `shield_hits = -2`
    so the compiled rule is `shield_hits = 1`. Every second capsule steps twice, but
    the `?` shield absorbs only one hit.
  - `siege_mode` (Uncommon, no tags): `damage_mult = 2.2`, `fire_rate_mult = 0.65`,
    `laser_width_mult = 1.3`. Slow, heavy shots (cooldown is divided by
    `fire_rate_mult` in `weapon_system.gd`, so 0.65 is a longer cooldown).
  - `hot_wire` (Rare, `power`): `cursor_keep = true`, `graze_cursor_every = 8`,
    `hitbox_mult = 1.15`. Buying leaves the cursor put, grazes advance it, and the
    ship is a bigger target.
- Rarity, display name, description, colour and glyph follow the existing card style
  (`glass_cannon`, `fever_chain`, `graze_engine`, `sticky_cursor`). No new art keys
  or image files were added; the cards fall back to their glyph because the level 1
  card-icon aliases do not exist yet (see blocker below).
- Added `tests/upgrades/test_upgrades_b11.gd` with exactly the named tests:
  - `test_new_cards_load_and_validate`
  - `test_new_cards_compile_expected_rules`
  - `test_new_cards_are_draftable`

## Test results
- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_upgrades_b11.gd`
  -> 1 script, 3 tests, 3 passing, 40 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 87 scripts, 338 tests, 337 passing, 1 failing, 4218/4224 asserts, ~61 s.
  - `tests/sim/*` and `tests/player/test_autopilot_v2.gd` (seeds 0..7 win) stay green.
  - The only failure is `tests/levels/test_level_one_art.gd::
    test_every_contract_key_resolves_from_level1` (6 failed asserts). This is the
    blocker described below; it is green when the three new cards are removed (verified
    by temporarily moving them out and re-running that script: 16/16 passed).

## Blocker (out of lease)
`tests/skins/test_asset_contract.gd::data_keys()` derives `card_icon_<id>` for every
`UpgradeDef` in `data/upgrades/` and `tests/levels/test_level_one_art.gd` requires each
to resolve from `res://assets/level1/`. Three new cards therefore need three new
aliases in `data/art/level1_keys.tres` (existing images, no new files):

```text
"card_icon_gamblers_bar": PackedStringArray("mut_score_mult"),
"card_icon_hot_wire": PackedStringArray("mut_crit"),
"card_icon_siege_mode": PackedStringArray("mut_wide_laser"),
```

`data/art/level1_keys.tres` is not in this ticket's assigned files, so it was not
edited. This is the "existing test blocks you" case: the named UPG-3 tests pass, and
the whole suite is otherwise green. A follow-up ticket owning `data/art/` should apply
the three aliases above (all reuse shipped `mut_*` images).

## Left
- Apply the three `level1_keys.tres` aliases above (out-of-lease follow-up) to make
  `test_level_one_art.gd` green again. No gameplay code needs to change.

## Assumptions
- `shield_hits = -2` is the correct additive effect for a card whose stated compiled
  value is `shield_hits = 1` (default 3). The card is non-stackable, so the value
  cannot drift further.
- `fire_rate_mult = 0.65` means "35% slower" because the weapon cooldown is
  `weapon.cooldown / fire_rate_mult`.
- "Draftable" is checked by drawing 200 seeded offers from the full registry and
  confirming each new id appears; the cards are non-stackable like most shipped cards.
