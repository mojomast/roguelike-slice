# UPG-13: Platelet Plating + Hemostasis

## Done

- Added `data/upgrades/platelet_plating.tres` (Uncommon): `shield_hits +1`,
  `hitbox_mult 0.9`, `speed_bonus -1` — sturdier but slightly slower.
- Added `data/upgrades/hemostasis.tres` (Rare): `shield_hits +1`,
  `shield_regen_time 6.0`, `damage_mult 0.8` — strong sustain with a real
  offensive cost.
- Both cards are untagged, so they do not join the seeded weapon draft.
- Added the two `card_icon_*` aliases to `data/art/level1_keys.tres` directly
  after `card_icon_ripple_laser`:
  - `card_icon_platelet_plating` -> `mut_shield_regen`
  - `card_icon_hemostasis` -> `mut_glass_cannon`
- Added `tests/upgrades/test_blood_cards_b41.gd` with the three named tests.

## Test results

- `tools/run_tests.sh -gselect=test_blood_cards_b41.gd`: 3/3 passed
  (38 asserts).
- `test_autopilot_v2.gd` (seeds 0..7 full run): 3/3 passed (12 asserts).
- `test_run_sim.gd` (seed-7 weapon draft): 3/3 passed (7 asserts).
- `test_level_one_art.gd`: 16/16 passed (342 asserts).
- Full suite `timeout 900 tools/run_tests.sh`: 167 scripts, 663 tests,
  663 passing, 15258 asserts, all passed.

## Assumptions

- Only existing `RuleSet.DEFAULTS` keys were used; no code or rule-set change.
- Card ids avoid the forbidden list and are unique in `data/upgrades/`.
- The two cards are intentionally non-stackable and untagged.
- Reused existing `mut_*` images for the level-1 card icons as specified.

## Left

- Nothing outstanding for this ticket.
