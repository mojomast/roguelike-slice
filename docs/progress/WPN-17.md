# WPN-17: Ink Lance

## Done

- Added `data/weapons/ink_lance.tres`: a PROJECTILE main-slot weapon with one
  very fast, narrow, piercing bolt per shot, a slightly longer cooldown than
  `shot` (0.13 s vs 0.11 s), and matching single-shot DPS. Essence is `pierce`.
- Added `data/patterns/player_ink_lance.tres`: SINGLE shape, count 1, speed
  1600, inline bullet with radius 3, 44x5 visual, `pierce = true`.
- Added `data/upgrades/ink_lance.tres`: Uncommon, untagged (`tags` empty), and
  rewires `shot_weapon` to `ink_lance`, mirroring Blood Needle's card.
- Added `data/art/level1_keys.tres` alias `card_icon_ink_lance ->
  mut_heavy_rounds`, inserted directly after `card_icon_magnet_core`.
- Added `tests/weapons/test_ink_lance.gd` with the three named contract tests.
- Kept the Godot-generated `tests/weapons/test_ink_lance.gd.uid`.

## Test results

- `tools/run_tests.sh -gselect=test_ink_lance.gd`: 1 script, 3 tests, 3 passing,
  38 asserts.
- `tests/player/test_autopilot_v2.gd`: 3 tests, 3 passing, 12 asserts.
- `tests/sim/test_run_sim.gd`: 3 tests, 3 passing, 7 asserts.
- Full suite `tools/run_tests.sh`: 220 scripts, 830 tests, 829 passing, 1
  pre-existing pending (`test_neon_storm.gd` needs a RenderingDevice), 21244
  asserts. No failures.

## Left

- Nothing for this ticket.

## Assumptions

- The `pierce` essence is the closest existing essence for a piercing ink bolt;
  no new essence was added.
- Uncommon is the existing rarity value 1, as used by Blood Needle.
- The card stays untagged so the seeded weapon draft in `test_run_sim.gd`
  (seed 7) keeps its pick.
