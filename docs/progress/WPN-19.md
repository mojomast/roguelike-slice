# WPN-19: Ripple Prism and Rail Burst

## Done

- `data/weapons/ripple_prism.tres`: RIPPLE kind, `wave` essence, cooldown 0.44 s,
  damage 5.5 and ripple growth 1.3. It reuses every Ripple VFX id. Damage per
  second remains 12.5, matching Ripple, while each ring is larger and stronger.
- `data/weapons/rail_burst.tres`: RAIL kind, `pierce` essence, cooldown 0.38 s and
  damage 7.0. It reuses the Rail beam and impact VFX. Damage per second is about
  18.42 versus Rail's 18.18, with faster, lighter shots.
- `data/upgrades/ripple_prism.tres` and `data/upgrades/rail_burst.tres`: Uncommon,
  untagged LASER-slot cards using the existing `laser_weapon` rule. Their embedded
  `rarity_weight() = 0.05` follows the existing Rivet Rifle/Piston Surge data-only
  pattern and preserves the seeded autopilot draft sequence.
- `tests/weapons/test_weapon_variants_wpn19.gd` and its Godot-generated `.uid`:
  the three named contract tests check unique weapon ids and tuning, every named
  VFX file, unique upgrade ids, and weapon grants through `RuleSet`.
- No shared code, existing data, power-bar decks, assets or existing tests changed.

## Test results

- Final focused run, `timeout 600 tools/run_tests.sh -gselect=test_weapon_variants_wpn19.gd`:
  **3/3 tests passed, 141 assertions**.
- Final autopilot regression run, `timeout 600 tools/run_tests.sh -gselect=test_autopilot_v2.gd`:
  **3/3 tests passed, 12 assertions** (seeds 0 through 7).
- Final whole-suite run, `timeout 900 tools/run_tests.sh`:
  **267 scripts, 1100 tests, 1098 passing, 1 failing, 1 pending**;
  **42479/42483 assertions**, 279.688 s. The pending test is the headless
  RenderingDevice check in `test_neon_storm.gd`.
- With both new cards temporarily removed for a baseline, the level-one art test
  passed **16/16 tests, 433 assertions**, and autopilot passed **3/3 tests, 12
  assertions**. The cards were then restored.

## What failed and why

The initial normal card weights changed seed 7's second draft to `scatter_rounds`,
and the autopilot died in sector 2. Lowering both new cards to the established
0.05 data-only draft weight fixed that regression; the final whole-suite autopilot
and simulation tests all pass.

The remaining failure is
`tests/levels/test_level_one_art.gd::test_every_contract_key_resolves_from_level1`
(four failed assertions). `Contract.data_keys()` derives `card_icon_<upgrade id>`
for every card, once for each of two HUD layouts. The two new ids therefore need
level-one mappings for `card_icon_ripple_prism` and `card_icon_rail_burst`. There
is no existing mapping for either id, and the required file is outside this lease.

## Left / blocker

An art-owning ticket needs to add these aliases to `data/art/level1_keys.tres`,
reusing existing images (no new PNG or artwork is needed):

```gdscript
"card_icon_ripple_prism": PackedStringArray("mut_wide_laser"),
"card_icon_rail_burst": PackedStringArray("mut_pierce"),
```

Then rerun `timeout 900 tools/run_tests.sh`. AC-001 is green; AC-002 is blocked
only by those out-of-lease mappings. Existing tests were not edited or weakened.

## Assumptions

- Both variants belong in the LASER slot, like their base weapons.
- Untagged Uncommon cards match the recent data-only weapon-variant convention.
- Reusing the base weapons' essences and VFX preserves their established behavior
  and appearance; only the exported tuning fields differ.
- Godot's import pass created unrelated untracked `.import`/`.uid` byproducts;
  those were removed. Only the seven assigned deliverables remain changed.
