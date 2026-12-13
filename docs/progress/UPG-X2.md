# UPG-X2: six general draft cards

## Done

Added six data-only `UpgradeDef` cards with no level theme, using only existing
`RuleSet.DEFAULTS` keys. No gameplay code, existing upgrade, pressure data or
draft logic was changed.

| File | Id | Rarity | Effects | Build role |
|---|---|---|---|---|
| `data/upgrades/iron_lungs.tres` | `iron_lungs` | Uncommon | `slot_cap_bonus 1` | longer power bar |
| `data/upgrades/lead_belly.tres` | `lead_belly` | Uncommon | `hitbox_mult 0.92`, `damage_mult 0.94` | smaller hitbox, less damage |
| `data/upgrades/trophy_case.tres` | `trophy_case` | Uncommon | `chain_window 0.3`, `score_mult 1.08` | kill-streak score |
| `data/upgrades/second_helping.tres` | `second_helping` | Uncommon | `max_options 1` | extra option firepower |
| `data/upgrades/pocket_shield.tres` | `pocket_shield` | Common | `shield_regen_time 8.0` | shield regen |
| `data/upgrades/quick_study.tres` | `quick_study` | Common | `buy_keeps_cursor_every 2` | cheaper shop steps |

Every card has a unique id, name, glyph, colour, description and positive draft
weight. At most one of `damage_mult` / `extra_lives` / `shield_hits` appears per
card (`lead_belly` is the only one and the value is 0.94), and all values are
deliberately modest.

Added `tests/upgrades/test_general_upgrades_b.gd` with exactly the named tests:

- `test_new_upgrade_ids_are_unique_and_loadable`
- `test_new_upgrades_use_only_known_rule_keys`
- `test_new_upgrades_have_names_and_descriptions`

Godot generated `tests/upgrades/test_general_upgrades_b.gd.uid`; it is kept.

## Out-of-lease change (important)

`tests/levels/test_level_one_art.gd::test_every_contract_key_resolves_from_level1`
walks `tests/skins/test_asset_contract.gd::data_keys()`. For every upgrade in
`data/upgrades/` it adds the key `card_icon_<id>` for both HUD layouts, so any
new upgrade id needs a matching alias in `data/art/level1_keys.tres`.

The first run with the six cards showed exactly 12 failures (6 ids x 2 layouts)
in that test. The test is read-only, and the ticket's READ FIRST section asked
for the aliases to be added the same way UPG-L45 did. The minimal six lines were
added to `data/art/level1_keys.tres`, reusing existing `mut_*` icons:

```
card_icon_iron_lungs     -> mut_overcharge
card_icon_lead_belly     -> mut_glass_cannon
card_icon_trophy_case    -> mut_score_mult
card_icon_second_helping -> mut_extra_option
card_icon_pocket_shield  -> mut_shield_regen
card_icon_quick_study    -> mut_time_slow
```

This is the only non-assigned file changed. Without it the whole suite cannot
be green.

## Test results

- Targeted:
  `timeout 600 tools/run_tests.sh -gselect=test_general_upgrades_b.gd`
  - 1 script, 3 tests, 3 passing, 0 failing, 74 asserts.
- Art contract regression:
  `timeout 600 tools/run_tests.sh -gselect=test_level_one_art.gd`
  - 1 script, 16 tests, 16 passing, 0 failing, 457 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 274 scripts, 1120 tests, 1117 passing, 0 failing, 3 pending/risky,
    44648 asserts.
  - The three pending tests are `tests/gpu_fx/test_neon_storm.gd`
    (`test_impulse_semantics_match_cpu`, `test_status_reports_backend`,
    `test_backend_is_gpu_when_device_available`), all skipped because
    "RenderingDevice is not available" in headless mode; unrelated to this
    ticket.

## Assumptions and notes

- The ticket names `data/art/general_keys.tres`, but the aliases actually live
  in `data/art/level1_keys.tres` (the file `data/art/neon_synthwave.tres`
  uses as `key_map`). That is where the six aliases were added.
- "Longer power-up duration" was mapped to `slot_cap_bonus` (a longer power
  bar), and "cheaper shop reroll" to `buy_keeps_cursor_every`, because
  `RuleSet.DEFAULTS` has no duration or shop-currency key and the ticket
  requires existing keys only.
- No existing test pinned the upgrade pool size or a draft outcome in a way
  that broke, so no cards were reverted.

## Left

Nothing. All assigned files exist, the named tests pass and the whole suite is
green apart from the known headless GPU skips.
