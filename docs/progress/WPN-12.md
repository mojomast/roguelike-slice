# WPN-12: Synapse Chain (data-only arc variant)

## Done

- `data/weapons/synapse_chain.tres`: `WeaponDef`, `kind = CHAIN` (3), same slot
  family as `arc` (rewired through `double_weapon`), `essence = &"arc"`.
  - `chain_range = 336.0` (arc 240.0, exactly 1.4x)
  - `damage = 2.2` (arc 2.4, softer per hit)
  - `cooldown = 0.238` (arc 0.26) so DPS is 9.24 vs arc 9.23 (~0.1% apart)
  - reuses `chain_arc` beam VFX and `zap_impact` hit VFX
- `data/upgrades/synapse_chain.tres`: Uncommon, untagged card, glyph `SC`,
  `effects = {"double_weapon": "synapse_chain"}` (same pattern as `arc_coil`
  and `side_winder`). No `weapon` tag, so the seeded seed-7 weapon draft is
  unchanged.
- `data/art/level1_keys.tres`: one alias inserted immediately after
  `"card_icon_mine_layer"`:
  `"card_icon_synapse_chain": PackedStringArray("mut_chain_lightning")`.
- `tests/weapons/test_synapse_chain.gd` (+ `.uid`): the three named tests.

## Test results

- `tools/run_tests.sh -gselect=test_synapse_chain.gd`: 3/3 tests, 25 asserts.
- `test_autopilot_v2.gd`: 3/3 tests, 12 asserts (seeds 0..7 win).
- `test_run_sim.gd`: 3/3 tests, 7 asserts (seed-7 weapon draft win).
- Full suite `tools/run_tests.sh`: 153 scripts, 566/566 tests, 13,677 asserts, all passed.

## Assumptions

- "DPS about the same" is met by scaling cooldown inversely with damage; the
  test allows 5% drift and the data sits at ~0.1%.
- Reuses arc's VFX ids and default `chain_hops` (4); no new VFX defined.
- Running Godot's import pass created untracked `*.import` sidecars under
  `assets/`; they are environment artifacts, not part of this ticket's diff.

## Left

Nothing. Changes are uncommitted.
