# SIM-5: weapon DPS table guard

## Done

- Added `tests/sim/test_weapon_dps_table.gd` and its Godot UID.
- The file loads every `WeaponDef` in `data/weapons/` and computes a nominal
  single-target DPS from the weapon's own fields with a helper at the top:
  `damage * pellets / cooldown`, where pellets are the rank-0 pattern bullet
  count (times `bursts`, default 1). BEAM damage is already per second, so its
  DPS is `damage`. Pierce, splash, chain hops and enemy count are ignored, as
  specified.
- `before_all` prints the whole table through `gut.p` and computes the median.
- Named tests (exact names):
  - `test_every_weapon_has_positive_dps`
  - `test_weapon_dps_stays_in_band`
  - `test_upgraded_weapon_beats_base`
- Band constants at the top: `BAND_LOW = 0.25`, `BAND_HIGH = 16.0` (multipliers
  of the median). The upper bound is wide because of Split Beam's shipped
  two-bolt volley; see the table note below.
- Only the three assigned deliverables were created. No production code, data,
  `docs/BALANCE.md`, art or existing test was changed.

## DPS table observed

| Weapon | Kind | DPS |
|---|---:|---:|
| arc | 3 CHAIN | 9.231 |
| blood_needle | 0 PROJECTILE | 9.000 |
| clot_bomb | 4 MISSILE | 6.923 |
| double | 0 PROJECTILE | 23.077 |
| helix | 0 PROJECTILE | 10.667 |
| hemo_lance | 1 BEAM | 16.500 |
| ink_lance | 0 PROJECTILE | 9.077 |
| laser | 1 BEAM | 15.000 |
| marrow_driver | 0 PROJECTILE | 9.062 |
| mine_layer | 0 PROJECTILE | 3.333 |
| missile | 4 MISSILE | 3.529 |
| missile_photon | 4 MISSILE | 6.923 |
| missile_spread | 4 MISSILE | 4.545 |
| missile_two_way | 4 MISSILE | 2.778 |
| piston_ram | 0 PROJECTILE | 9.091 |
| rail | 2 RAIL | 18.182 |
| rail_burst | 2 RAIL | 18.421 |
| rear_guard | 0 PROJECTILE | 23.077 |
| ripple | 5 RIPPLE | 12.500 |
| ripple_prism | 5 RIPPLE | 12.500 |
| rivet_rifle | 0 PROJECTILE | 9.091 |
| scatter | 0 PROJECTILE | 8.909 |
| shot | 0 PROJECTILE | 9.091 |
| side_winder | 0 PROJECTILE | 23.077 |
| splat_shotgun | 0 PROJECTILE | 9.091 |
| split_beam | 0 PROJECTILE | 125.000 |
| synapse_chain | 3 CHAIN | 9.244 |
| wave | 0 PROJECTILE | 6.944 |

28 weapons. Median DPS = 9.091, so the accepted band is
`[2.273, 145.455]`.

The top outlier is `split_beam`: two 7.5-damage bolts every 0.12 s, a nominal
125 DPS. It is shipped data and existing tests pin those values, so the band
upper bound is set to 16x the median instead of the 4x example in the ticket.
The low end is `missile_two_way` at 2.778 DPS (0.31x median), which is why the
lower bound stays at 0.25x. A stray extra zero moves any weapon outside one of
these bounds unless its base DPS is below about 9.1; this is a coarse typo
guard, not a per-family tuning check.

## Upgrade tiers

`data/weapons/` has no per-weapon tier `.tres` and every shipped weapon has
`charge_time = 0`, so no weapon currently opts into the charged-release tier
path. The only upgrade tier a weapon owns is its full-charge release fields,
which `WeaponSystemFire` consumes as `charge_damage_mult` damage across
`charge_pattern_mult` volleys. `test_upgraded_weapon_beats_base` therefore
compares each non-BEAM weapon's top-tier DPS (`base * charge_damage_mult *
charge_pattern_mult`) with its base DPS and asserts it is strictly greater;
BEAM weapons have no charge tier (`WeaponSystem._supports_charge` excludes
them). If a future weapon data change removes the tier multiplier, the test
fails rather than silently skipping.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_weapon_dps_table.gd`:
  **3/3 tests passed, 86 assertions, 0.407 s.**
- `timeout 900 tools/run_tests.sh`: exit status 0, **388 scripts, 1,660 tests,
  1,657 passing, 3 pending, 85,711 assertions, 683.383 s.** The three pending
  tests are the existing `tests/gpu_fx/test_neon_storm.gd` checks that need a
  RenderingDevice; they are skipped headless and are not failures. Godot printed
  the usual ObjectDB/resource leak warnings at shutdown.

## Left

No remaining SIM-5 work. Nothing is blocked.

## Assumptions

- "Nominal single-target DPS" ignores pierce, splash, chain hops, missile count
  rules and option fire, as the ticket states.
- Pellets are the pattern's rank-0 bullet count; `bursts` is included because it
  is the exported "volleys per trigger" field, though every shipped player
  pattern leaves it at 1.
- BEAM `damage` is per second, matching `WeaponSystemFire.tick_beam`.
- No per-weapon tier data exists today, so the tier check uses the weapon's own
  charge-release fields; this keeps the check non-vacuous without inventing
  data or editing `data/`.
- The import pass created many unrelated untracked `.import`/`.uid` sidecars
  under `assets/` and `src/`; only the three assigned deliverables were staged
  for the diff, and no generated asset file was edited or removed.
