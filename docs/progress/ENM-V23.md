# ENM-V23: four data-only enemy variants (levels 2 & 3)

## What is done

Four new `EnemyDef` resources, none wired into a stage yet:

| Variant | Base | Reused sprite key | hp | points | Fire / move tweak |
|---|---|---|---|---|---|
| `hornet_elite` | `hornet` | `enemy_hornet` | 2.0 -> 3.5 (+75%) | 250 -> 400 | fire_interval 2.4 -> 1.92 (+25% rate); bigger body 54x38, gold tint, hitbox 16 |
| `swarmling_pack` | `swarmling` | `enemy_swarmling` | 1.0 -> 0.5 | 50 -> 60 | faster weave: speed 320 -> 400, amplitude 40 -> 48, frequency 2.5 -> 3.2; body 36x36, cyan tint |
| `plasma_cell_elite` | `plasma_cell` | `enemy_plasma_cell` | 0.5 -> 1.0 (+100%) | 25 -> 60 | body 30x30, pink tint; `fire_interval` 1.28 for the day it gets a gun |
| `vein_crawler_heavy` | `vein_crawler` | `enemy_vein_crawler` | 2.5 -> 5.0 (+100%) | 300 -> 600 | fire_interval 1.8 -> 2.6 (slower), ground walk 60 -> 40; body 56x48, violet tint, hitbox 16 |

`vein_crawler_heavy` keeps the base crawler's bespoke scene (it is a
`GroundWalker`, not a composed `Mover`), regenerated from the base scene with the
new size, tint, hp, points, hitbox, walk speed and emitter values so the scene
and the def agree (the factory-wide check in `tests/enemies/test_enemy_factory.gd`
compares `Health.max_hp` to `def.hp`).

New test `tests/enemies/test_enemy_variants_l23.gd`:
- `test_variants_load_with_documented_keys`: each variant loads, has a unique
  id/display name, reuses its base's sprite key, and that key appears in
  `docs/ASSET_CONTRACT.md`.
- `test_variants_are_stronger_or_faster_than_base`: each is a bigger, tinted
  body and is compared to its base (hp/points/fire rate/speed/frequency as
  appropriate), plus built-entity points and hp match the def.

No stage data, existing enemy, pattern, art or test was touched. No new art
keys: every variant reuses a key already documented in the asset contract.

## Test results

- Named: `timeout 600 tools/run_tests.sh -gselect=test_enemy_variants_l23.gd`
  -> scripts 1, tests 2, passing 2, asserts 74.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> scripts 267, tests 1099, passing 1098, 1 pending/risky
  (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`,
  "RenderingDevice is not available" in this headless sandbox), asserts 42430.
  No failures.

## Assumptions / notes

- The ticket says variants have "higher hp and points" but then per-archetype
  "swarm: lower hp, faster move". For `swarmling_pack` the archetype clause wins:
  hp is halved, move is faster, and points are nudged up (50 -> 60) so the faster
  pack still pays a little more than the base fodder.
- `plasma_cell` (and therefore its elite) has no fire pattern, so `fire_interval`
  is inert until a later ticket gives it a gun; it is set shorter to match the
  elite fire-rate intent rather than left at the default.
- `vein_crawler`'s base scene uses the shared `enemy_turret` art; the heavy
  instead uses the crawler's own documented `enemy_vein_crawler` key so the def
  and scene agree, tinted violet and drawn larger.
- Importing the project generated many untracked `*.import` files for assets
  that were not previously imported; they were removed after the runs so only
  the delivered files remain. The test `.uid` is kept.
