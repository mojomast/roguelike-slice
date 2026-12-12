# UPG-7: data-only rule-bender cards (Bullet Eater, Steady Hands, Hive Mind)

## Done

- Added three `UpgradeDef` `.tres` cards using only existing `RuleSet.DEFAULTS` keys:
  - `data/upgrades/bullet_eater.tres` — Uncommon, `cancel_on_kill_radius` 70, `score_mult` 1.1.
  - `data/upgrades/steady_hands.tres` — Common, `hitbox_mult` 0.85, `fire_rate_mult` 0.95.
  - `data/upgrades/hive_mind.tres` — Rare, `max_options` +1, `options_block` true, `damage_mult` 0.9.
- None of the cards carries the `weapon` tag, so the seed-7 weapon draft in
  `tests/sim/test_run_sim.gd` is unaffected.
- Added one `card_icon_<id>` alias per card to `data/art/level1_keys.tres`, directly
  after the `card_icon_sticky_cursor` line, reusing existing `mut_*` images:
  - `card_icon_bullet_eater` -> `mut_ricochet`
  - `card_icon_steady_hands` -> `mut_rapid_fire`
  - `card_icon_hive_mind` -> `mut_extra_option`
- Wrote `tests/upgrades/test_upgrades_b17.gd` with the three contract tests
  (`test_b17_cards_load_and_validate`, `test_b17_cards_use_known_rule_keys`,
  `test_b17_cards_are_draftable`). Godot generated the matching `.uid`.

## Test results

- `timeout 900 tools/run_tests.sh -gselect=test_upgrades_b17.gd`
  - 1 script, 3 tests, 3 passing, 51 asserts, all passed.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 107 scripts, 397 tests, 396 passing, 1 pending/risky (pre-existing
    `tests/levels/test_mid_boss_stages.gd::test_stage_1_has_gatekeeper_mid_boss`,
    documented in `docs/progress/HOOK-3.md`), 9239 asserts.
  - No failing tests. `test_upgrades_b11.gd::test_new_cards_are_draftable` stayed green
    with the larger pool, so no rarity changes were needed.

## Assumptions / notes

- Rarity values follow the spec exactly (Bullet Eater Uncommon, Steady Hands Common,
  Hive Mind Rare); `UpgradeDef.rarity` is 0/1/2 for Common/Uncommon/Rare.
- Descriptions and colours follow the existing card style; glyphs are "BE", "SH", "HM".
- Running the suite makes Godot regenerate `*.import` sidecar files under `assets/`.
  They are untracked build artifacts and are not part of this ticket's diff.
- No code, data levels, assets or existing tests were modified.

## Left

- Nothing outstanding.
