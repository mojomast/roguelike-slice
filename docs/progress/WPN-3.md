# WPN-3: Scatter shotgun (data + tests)

## Done

- `data/patterns/player_scatter.tres`: 7-pellet FAN, 70 deg total spread, speed 420.
  Reuses `data/bullets/player_shot.tres` (existing `bullet_player` sprite key), so no
  new art key is introduced.
- `data/weapons/scatter.tres`: PROJECTILE, `player_scatter`, cooldown 0.55 s,
  0.7 damage per pellet, `options_fire = true`, `muzzle_shot` (existing VFX id).
  `max_range = 840` documents the intended reach; projectiles are actually limited
  by the bullet lifetime.
- `data/upgrades/scatter_rounds.tres`: rewires `double_weapon` to `scatter`, tagged
  `weapon`, rarity RARE (2). The rare weight keeps the fixed-seed draft sims green
  (`tests/sim/test_run_sim.gd` seed 7 still picks a laser rewire). No code changes.
- `tests/weapons/test_scatter.gd` (+ Godot-generated `.uid`) with exactly:
  - `test_scatter_weapon_loads`
  - `test_scatter_pattern_is_a_wide_fan`
  - `test_scatter_rounds_rewires_double_slot`

## Design notes / assumptions

- `PatternDef` has no lifetime field and no speed-jitter field. Close range is
  therefore data-driven through a low speed (420 vs the double's 960): with the
  shared `player_shot` 2.0 s lifetime the scatter reaches ~840 px vs ~1920 px for
  the double. Doing this without a bullet edit is required because `data/bullets/`
  is outside this ticket's lease. If per-weapon range is wanted later, a
  `BulletDef`/`PatternDef` change (plus its own ticket) is the clean route.
- The fan is symmetric around forward and spans the full `spread_deg`: outer
  headings are -35 deg and +35 deg for the 7 pellets.
- The card id necessarily adds the asset-contract key
  `card_icon_scatter_rounds` (see blocker below).

## Test results

- Named file: `tools/run_tests.sh -gselect=test_scatter.gd`
  - 3/3 tests pass, 35 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 87 scripts, 338 tests, 337 passing, 1 failing (4204/4206 asserts).
  - Only failure: `tests/levels/test_level_one_art.gd::test_every_contract_key_resolves_from_level1`
    (two asserts, because the contract checks the default and the level HUD layouts).
  - All sims and autopilot seeds 0..7 pass, including `tests/sim/*` and
    `tests/player/test_autopilot_v2.gd`.

## Blocker: new upgrade id needs a card icon (out of lease)

`Contract.data_keys()` derives one key per shipped upgrade:
`card_icon_<upgrade id>`. Adding `data/upgrades/scatter_rounds.tres` therefore adds
`card_icon_scatter_rounds`, and `test_level_one_art` requires it to resolve from
`assets/level1`. There is no spare/unused card icon alias: the 33 existing
`card_icon_*` aliases map exactly to the 33 pre-existing upgrade ids.

Per the ticket rules I did not touch `assets/` or `data/art/`. Proposed fix for the
art owner (reuses an existing image, no new PNG needed):

```gdscript
# data/art/level1_keys.tres -> aliases
"card_icon_scatter_rounds": PackedStringArray("mut_spread_shot"),
```

or land a dedicated `card_icon_scatter_rounds.png` in `assets/level1/ui_cards/`.
Once either lands, the level-one art test and the whole suite go green. No other
keys are needed: the weapon, pattern and muzzle VFX reuse existing keys.

## Left

- Art mapping above (owned by the level-1 art worker).
- Nothing else; no gameplay code changes were made.
