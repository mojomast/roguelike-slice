# WPN-1 progress: Ripple laser and charge shot

## Done

- Added `WeaponDef.Kind.RIPPLE` at the end of the enum (numeric value 5).
- Added data fields on `WeaponDef`:
  - `ripple_speed`, `ripple_start_radius`, `ripple_growth`, `ripple_lifetime`
  - `charge_time`, `charge_damage_mult`, `charge_pattern_mult`, `charge_spread_deg`
  - `charge_vfx` (VFX id played while charging and stopped on release/cancel)
- Implemented live ripple rings in `WeaponSystem` (`ripples: Array[RippleRing]`).
  A ring starts at the muzzle, moves forward at `ripple_speed`, and its radius is
  `ripple_start_radius + ripple_growth * distance_travelled`. It expires after
  `ripple_lifetime` or when its centre leaves the screen.
- Ripple damage uses the same `CombatSpace.overlap_circle` / `WorldContext.damage`
  path as rail and chain. Each ring keeps a per-ring set of entities already hit,
  so every enemy is damaged once per ring.
- Implemented charge fire for every non-BEAM weapon (`PROJECTILE`, `RAIL`,
  `CHAIN`, `MISSILE`, `RIPPLE`):
  - Holding fire accumulates charge up to `charge_time`; no normal shot fires.
  - A full-charge release fires the weapon's charged shot: `charge_damage_mult`
    scales damage, `charge_pattern_mult` fires extra pattern volleys and
    `charge_spread_deg` fans them out.
  - Releasing early fires nothing (documented choice from the ticket).
  - `BEAM` is unchanged; `charge_time = 0` keeps the old auto-fire behaviour
    exactly.
- Added `data/weapons/ripple.tres` (`id = &"ripple"`, cooldown 0.32, damage 4.0,
  ripple tuning, and VFX ids).
- Added `data/vfx/defs/ripple_muzzle.tres`, `ripple_ring.tres`,
  `ripple_impact.tres`, `ripple_charge.tres`, all built only from existing VFX
  blocks (`glow_sprite`, `ring`, `emitter`, `sound`). No new shaders or blocks.
- Added `tests/weapons/test_ripple.gd` with the three contract tests:
  `test_ripple_ring_grows_with_distance`, `test_ripple_hits_each_enemy_once`,
  `test_charge_shot_needs_full_charge`.

## Left / notes for the coordinator

- Godot is not installed in this sandbox, so the GUT suite was not run here.
  The code was checked by hand against the neighbouring source APIs and style.
  Please run `tools/run_tests.sh -gselect=test_ripple.gd` plus the existing
  `test_weapon_system.gd` and `test_weapon_library.gd`.
- `.uid` files were intentionally not created; let the coordinator generate them.
- All changes are left uncommitted, and only the WPN-1 assigned files were touched.

## Assumptions

- "Projectile weapon" for the charge feature means any non-BEAM weapon that
  fires discrete volleys (`PROJECTILE`, `RAIL`, `CHAIN`, `MISSILE`, `RIPPLE`).
  Continuous `BEAM` keeps its current behaviour; every `charge_time = 0`
  weapon is untouched.
- A charged shot uses `charge_damage_mult` directly on rail/chain/ripple damage.
  For `PROJECTILE` bullets the damage lives on the shared `BulletDef`, so the
  charged volley grows through `charge_pattern_mult` extra pattern volleys
  (fanned by `charge_spread_deg`) instead of mutating a shared bullet resource.
- `ripple.tres` keeps `charge_time = 0.0`, so the ripple weapon fires normally;
  the charge mechanic is generic and is covered by the test that temporarily
  gives the shot weapon a charge time.
- Rings are treated as expanding damage circles for hit resolution (the visual
  is a ring); a per-ring hit set guarantees one hit per enemy regardless of the
  exact annulus geometry.

## Rule-bender proposal for UPG-1

Preferred (no new rule key, no code change): card **"RIPPLE FIELD"**, rarity
rare, power tag, description "LASER fires widening ripple rings instead of a
beam." Effects:

```gdscript
{"laser_weapon": "ripple"}
```

`PowerBar.weapon_for_group` already reads `laser_weapon`, so the LASER slot
becomes the ripple weapon as soon as this card is drafted. If UPG-1 wants the
bend to be reversible per run instead of a slot override, a future key
`laser_weapon_override` could do the same thing, but it is not needed for
WPN-1.
