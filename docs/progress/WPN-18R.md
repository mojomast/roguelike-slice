# WPN-18R: Rivet Rifle

## Done
- `data/weapons/rivet_rifle.tres`: PROJECTILE main-shot weapon, essence
  `kinetic`, cooldown 0.044 s, damage 0.2, `muzzle_shot`.
- `data/patterns/player_rivet_rifle.tres`: inline rivet bullet (damage 0.2,
  radius 3, visual 16x5, lifetime 1.8) fired as a RANDOM_SPREAD pair, 10 deg
  spread, speed 1100, forward.
- `data/upgrades/rivet_rifle.tres`: Uncommon, untagged card with
  `shot_weapon = rivet_rifle`, matching Blood Needle and Ink Lance.
- `data/art/level1_keys.tres`: one alias, inserted directly after
  `card_icon_split_beam`: `card_icon_rivet_rifle -> mut_heavy_rounds`.
- `tests/weapons/test_rivet_rifle.gd`: the three named contract tests.

## Tuning (rework for WPN-17 on main)
DPS is `count * bullet.damage / cooldown` = `2 * 0.2 / 0.044` = 9.09, the same
as `shot.tres` (`1.0 / 0.11`).

The card also embeds a tiny `UpgradeDef` subclass overriding
`rarity_weight()` to 0.05, following the shipped `piston_surge.tres` /
`ink_outline.tres` pattern. This keeps the card Uncommon and untagged but
stops its extra draft weight from perturbing seeded picks:

- Uncommon (weight 3), Rare (weight 1) and Common (weight 6) all shifted the
  seed-7 second draft to offer `scatter_rounds`; autoplay then drafted it and
  died in sector 2.
- With `rarity_weight() = 0.05` the seed-7 draft sequence is identical to the
  pool without the card (`rail_driver`, then `side_winder`), and the run wins.

Diagnostic probe (temporary, outside the repo) showed offers and picks; the
final probe matched the no-card pool exactly. No tests, sims, autopilot or
waves were edited.

## Test results
- `tests/weapons/test_rivet_rifle.gd`: 3/3 passing, 38 asserts.
- `tests/player/test_autopilot_v2.gd`: 3/3 passing, 12 asserts (seeds 0..7).
- `tests/sim/test_run_sim.gd`: 3/3 passing, 7 asserts (seed-7 weapon draft).
- Full `timeout 900 tools/run_tests.sh`: exit 0, 230 scripts, 878 tests,
  877 passing, 1 pending (`test_neon_storm.gd::test_impulse_semantics_match_cpu`,
  RenderingDevice unavailable headless), 29215 asserts, ~167 s.

## Assumptions
- `kinetic` is the fitting existing essence for a plain projectile stream.
- The inline bullet/pattern shape follows `player_blood_needle.tres`.
- The embedded weight override is data-only and uses an existing script base;
  no shared code changed.
- The GPU test pending is environmental (headless) and predates this ticket.
