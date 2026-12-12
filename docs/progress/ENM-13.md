# ENM-13: Sower (data-only enemy)

## Done

- `data/enemies/sower.tres`: Sower enemy. Gentle SINE sweep at -200 px/s
  (amplitude 55, frequency 0.7), hp 3.0 (3x the dart's 1 hp), hitbox 16,
  points 250, `fire_interval` 0.6 s, `fire_delay` 0.3 s, `enemy_sower`
  intended sprite key (see stand-in note), `explode_small` death VFX.
- `data/patterns/sower_seeds.tres`: one seed per drop, fired backward
  (angle 0 = right, behind the left-flying Sower), offset 24 px behind,
  speed 80 px/s, braking with `accel = -45` down to `min_speed = 12`,
  `lifetime = 3.5 s` so each seed lingers as a floating hazard.
- `tests/enemies/test_sower.gd` (plus Godot-generated `.uid`) with exactly
  the contract tests:
  - `test_sower_loads_and_builds`
  - `test_sower_leaves_lingering_seeds`
  - `test_sower_seeds_are_slow`
- Not wired into any stage or level data.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_sower.gd`
  - 1 script, 3/3 tests passed, 41 asserts.
- `timeout 900 tools/run_tests.sh`
  - 117 scripts, 427 tests, 425 passing, 2 pre-existing pending/risky
    (`test_mid_boss_stages.gd`, `test_stage_2_b18_hookup.gd`; unrelated to
    ENM-13, documented in HOOK-3/HOOK-5B progress notes), 0 failures.

## Sprite key stand-in

The intended key is `enemy_sower`, but that key is not yet in
`docs/ASSET_CONTRACT.md`, which is outside this ticket's lease.
`tests/skins/test_asset_contract.gd` fails any enemy key missing from the
contract, and `tests/levels/test_level_one_art.gd` checks that contract keys
resolve from `assets/level1`. Until the art bee lands `enemy_sower` and the
contract is updated, `sower.tres` uses the closest existing sine-flyer key,
`enemy_weaver`. Swap `sprite_key` to `enemy_sower` once both exist.

## Assumptions

- "3x a dart" means 3.0 hp (the dart uses the default 1.0 hp).
- "Good score" = 250 points, above the 150-200 band of similar mid enemies.
- Seeds fire at angle 0 (to the right) because the Sower flies right-to-left,
  so the right side is behind it.
