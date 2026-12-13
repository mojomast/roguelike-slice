# UPG-L45: level 4/5 themed draft cards

## Done

Added six data-only `UpgradeDef` cards using only existing `RuleSet.DEFAULTS`
keys. Three are themed for level 4 (Cel Shock / toon) and three for level 5
(Hive Forge / biomech). No gameplay code, existing upgrade, pressure data or
draft logic was changed.

| File | Id | Rarity | Effects | Theme |
|---|---|---|---|---|
| `data/upgrades/ink_overdrive.tres` | `ink_overdrive` | Common | `fire_rate_mult 1.12`, `capsule_magnet 18.0` | ink |
| `data/upgrades/cel_shaded_plating.tres` | `cel_shaded_plating` | Uncommon | `shield_hits 1`, `hitbox_mult 0.95` | cel |
| `data/upgrades/pop_art_barrage.tres` | `pop_art_barrage` | Uncommon | `missile_count 1`, `laser_width_mult 1.15` | comic |
| `data/upgrades/hive_resonance.tres` | `hive_resonance` | Uncommon | `cancel_on_kill_radius 30.0`, `chain_window 0.4` | hive |
| `data/upgrades/forge_temper.tres` | `forge_temper` | Uncommon | `damage_mult 1.08`, `laser_width_mult 1.1` | forge |
| `data/upgrades/steam_surge.tres` | `steam_surge` | Common | `speed_bonus 1`, `shield_regen_time 7.0` | steam |

Each card is tagged `power` (none rewires a weapon), has a unique id, glyph,
colour, description and positive draft weight. At most one of
`damage_mult` / `extra_lives` / `shield_hits` appears per card, and all values
are deliberately small.

Added `tests/upgrades/test_level45_upgrades.gd` with exactly the named tests:

- `test_new_upgrade_ids_are_unique_and_loadable`
- `test_new_upgrades_use_only_known_rule_keys`
- `test_new_upgrades_have_names_and_descriptions`

Godot generated `tests/upgrades/test_level45_upgrades.gd.uid`; it is kept.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_level45_upgrades.gd`
  - 1 script, 3 tests, 3 passing, 0 failing, 84 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_level_one_art.gd`
  - 1 script, 16 tests, 16 passing, 0 failing, 445 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 259 scripts, 1059 tests, 1058 passing, 0 failing, 1 pending/risky,
    39508 asserts.
  - The one pending test is `tests/gpu_fx/test_neon_storm.gd::
    test_impulse_semantics_match_cpu` ("RenderingDevice is not available"),
    which is the known headless GPU-only test and unrelated to this ticket.

## Out-of-lease change (important)

`tests/levels/test_level_one_art.gd::test_every_contract_key_resolves_from_level1`
walks `tests/skins/test_asset_contract.gd::data_keys()`. For every upgrade in
`data/upgrades/` it adds the key `card_icon_<id>` (for both the default and
level 1 HUD layouts). Any new upgrade id therefore needs a matching icon alias,
or the key resolves to `""` and the test fails.

The first run with the six cards showed exactly 12 new failures (6 ids x 2
layouts) in that test. The test is read-only and the missing aliases live in
`data/art/level1_keys.tres`, which is outside this ticket's assigned files.
Following the shipped UPG-14R precedent, I made the minimal alias insert in
that one file so the existing test stays green and the cards get real art:

```
card_icon_ink_overdrive       -> mut_adrenaline
card_icon_cel_shaded_plating  -> mut_platelet_plating
card_icon_pop_art_barrage     -> mut_scatter_rounds
card_icon_hive_resonance      -> mut_hive_mind
card_icon_forge_temper        -> mut_heavy_rounds
card_icon_steam_surge         -> mut_second_wind
```

This is the only changed file outside the named deliverables. It is text-only
data (no assets, no new art), but it is a lease exception and is called out
here rather than left silent.

## Assumptions / notes

- No draft-outcome or pool-size test broke with normal draft weights, so no
  card had to be reverted and no `rarity_weight` override was needed
  (`tests/sim/test_run_sim.gd` and `tests/core/test_run_state.gd` stayed green).
- `cancel_on_kill_radius`, `chain_window`, `capsule_magnet`, `missile_count`,
  `laser_width_mult`, `hitbox_mult`, `shield_regen_time` and `speed_bonus` all
  already exist in `RuleSet.DEFAULTS`; no new rule keys.
- Nothing was committed.
