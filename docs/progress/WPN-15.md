# WPN-15: Splat Shotgun (data-only SHOT variant)

## Status: done

Data-only player MAIN-shot variant. No gameplay code changed.

## Delivered

- `data/weapons/splat_shotgun.tres` — `WeaponDef`, projectile, `essence = &"split"`,
  `cooldown = 0.33` (long reload over the 0.11 shot), `damage = 0.6`,
  `muzzle_vfx = &"muzzle_shot"`.
- `data/patterns/player_splat_shotgun.tres` — `FAN` of `count = 5` pellets across
  `spread_deg = 30` at `speed = 620` (slower than the 980 shot). Its embedded
  bullet (`player_splat_shotgun_bullet`) is small (`radius 4`, `visual_size 16x12`,
  paint orange), hits for `0.6`, has `lifetime = 0.45` for a short reach, and uses
  the existing `accel = -700` / `min_speed = 140` fields so the pellets brake in
  flight (the toon paint-splat falloff). No code change was needed.
- `data/upgrades/splat_shotgun.tres` — Uncommon, untagged card that sets
  `shot_weapon = "splat_shotgun"`, mirroring `data/upgrades/blood_needle.tres`.
  Intentionally no `weapon` tag so the seeded seed-7 weapon draft is unchanged.
- `data/art/level1_keys.tres` — one alias inserted directly after
  `card_icon_marrow_driver`: `card_icon_splat_shotgun -> mut_heavy_rounds`.
- `tests/weapons/test_splat_shotgun.gd` (+ `.uid`) with the three named tests.

DPS check: 5 pellets x 0.6 / 0.33 = 9.09 vs shot 1.0 / 0.11 = 9.09, inside the
10% contract tolerance.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_splat_shotgun.gd`
  — 3/3 tests passed, 46 asserts.
- `test_autopilot_v2.gd` (seeds 0..7) — 3/3 tests passed, 12 asserts.
- `test_run_sim.gd` (seed-7 weapon draft) — 3/3 tests passed, 7 asserts.
- `timeout 900 tools/run_tests.sh` full suite — 196 scripts, 751 tests, 751
  passing, 16,916 asserts, 0 failures (145.88s). Godot printed its usual exit
  leak warnings (63 ObjectDB instances, 8 resources); GUT reported all green.

## Assumptions / notes

- The ticket's second test name (`..._slow_heavy_piercing_slugs`) is kept exactly
  as named, but it asserts the Splat Shotgun spec: five slower, smaller pellets
  that brake in flight over a short range, with a longer cooldown and the same
  nominal DPS as the shot. The pellets do not use `BulletDef.pierce`.
- `essence = &"split"` is an existing essence (`data/fusion/essences/split.tres`)
  and fits the fan of pellets; `test_fusion.gd` validates the id.
- Short range is expressed as a short `lifetime` plus negative `accel`; no new
  weapon/pattern fields were added.
- No `data/levels`, `assets/`, `data/music`, sims, autopilot or existing tests
  were edited. New `*.tres` files did not need `.uid` companions.
