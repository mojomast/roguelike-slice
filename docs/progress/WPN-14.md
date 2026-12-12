# WPN-14: Marrow Driver (data-only SHOT variant)

## Status: done

Data-only player MAIN-shot variant. No gameplay code changed.

## Delivered

- `data/weapons/marrow_driver.tres` — `WeaponDef`, projectile, `essence = &"pierce"`,
  `cooldown = 0.16` (short penalty over the 0.11 shot), `damage = 1.45`,
  `muzzle_vfx = &"muzzle_shot"`.
- `data/patterns/player_marrow_driver.tres` — one-slot `SINGLE` pattern at
  `speed = 560` (slower than the 980 shot). Its embedded bullet
  (`player_marrow_driver_bullet`) is fatter (`radius 7`, `visual_size 34x14`),
  hits for `1.45`, and sets the existing `pierce = true` field so it passes
  through a target, hitting each target once.
- `data/upgrades/marrow_driver.tres` — Uncommon, untagged card that sets
  `shot_weapon = "marrow_driver"`, mirroring `data/upgrades/blood_needle.tres`.
  Intentionally no `weapon` tag so the seeded seed-7 weapon draft is unchanged.
- `data/art/level1_keys.tres` — one alias inserted directly after
  `card_icon_blood_needle`: `card_icon_marrow_driver -> mut_heavy_rounds`.
- `tests/weapons/test_marrow_driver.gd` (+ `.uid`) with the three named tests.

DPS check: 1.45 / 0.16 = 9.06 vs shot 1.0 / 0.11 = 9.09 (about 0.3% apart),
within the 10% contract tolerance.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_marrow_driver.gd`
  — 3/3 tests passed, 39 asserts.
- `test_autopilot_v2.gd` (seeds 0..7) — 3/3 tests passed, 12 asserts.
- `test_run_sim.gd` (seed-7 weapon draft) — 3/3 tests passed, 7 asserts.
- `timeout 900 tools/run_tests.sh` full suite — 167 scripts, 663 tests, 663
  passing, 15,254 asserts, 0 failures.

## Assumptions / notes

- "Pierces one enemy" uses the existing `BulletDef.pierce` boolean, which passes
  through targets and hits each target once. No code change was allowed, and
  there is no pierce-count field.
- `speed = 560` keeps the slug visibly slower than the shot's 980; the heavy
  read comes from the bigger hitbox, fatter sprite and heavier per-hit damage.
- No `data/levels`, `assets/`, `data/music`, sims, autopilot or existing tests
  were edited. New `*.tres` files did not need `.uid` companions.
