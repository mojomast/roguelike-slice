# WPN-11: Clot Bomb (MISSILE-slot variant)

## Done

- `data/weapons/clot_bomb.tres`: data-only `WeaponDef`, `kind = MISSILE`, `essence = &"blast"`.
  Slow lightly homing glob: speed 180 (photon 260), turn 2.0 (photon 2.5), lifetime 4.5,
  blast radius 72 (photon 34). Long cooldown 2.6 s and 18 damage keep DPS at the
  photon's 9.0 / 1.3 (both 6.923 DPS). Reuses `missile_launch`, `missile_trail`,
  `explode_missile`, so no new art or VFX ids.
- `data/upgrades/clot_bomb.tres`: Uncommon (rarity 1), untagged card whose effect
  `missile_weapon = "clot_bomb"` rewires the MISSILE slot like `mine_layer.tres`.
- `data/art/level1_keys.tres`: one alias `card_icon_clot_bomb -> mut_scatter_rounds`,
  inserted immediately after the `card_icon_side_winder` line as specified.
- `tests/weapons/test_clot_bomb.gd` (+ `.uid`): the three named contract tests.

## Tests run

- `timeout 600 tools/run_tests.sh -gselect=test_clot_bomb.gd`
  - 1 script, 3 tests, 3 passing, 30 asserts.
- `godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd -gexit`
  - 1 script, 3 tests, 3 passing, 12 asserts (seeds 0..7 still win).
- `godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/sim/test_run_sim.gd -gexit`
  - 1 script, 3 tests, 3 passing, 7 asserts (seed-7 weapon draft unchanged).
- `timeout 900 tools/run_tests.sh`
  - 149 scripts, 554 tests, 554 passing, 13268 asserts, all green.

The full-suite run re-imported the project and created untracked `*.import`
sidecars under `assets/level1/2/3`; they were removed afterwards so only the
leased files differ.

## Assumptions / notes

- No code changes: `clot_bomb` has no `MissileSwarm.PATTERNS` entry, so it uses the
  default `down` flight pattern (slow homing), which matches the "lightly homing
  glob" spec. Adding an explicit pattern would need a `missile_swarm.gd` ticket.
- The card is intentionally untagged so the seed-7 weapon draft and autopilot
  picks are unchanged; the sims above confirm this.
- Icon reuses `mut_scatter_rounds` through the level-1 alias map, satisfying
  `test_every_contract_key_resolves_from_level1`.
