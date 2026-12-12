# ENM-15: Orbiter enemy (data only)

## Done

- `data/enemies/orbiter.tres` — `id` `orbiter`, display name "Orbiter".
  - `STOP_AND_GO` movement: flies in at -170 px/s, parks at `stop_x = 990`
    (right third of the 1280-wide field), holds for 5.0 s, then leaves at
    -230 px/s.
  - `hp = 4.0` (four darts), `points = 900`, hitbox radius 26, size 64x64.
  - One pattern, `fire_interval = 0.35`, `fire_delay = 1.0`, telegraph 0.4.
- `data/patterns/orbiter_cross.tres` — `orbiter_cross`: four-way `RING`
  (`count = 4`), speed 180 px/s, short two-round bursts (`bursts = 2`,
  `burst_gap = 0.05`), `spin_deg = 8.0`. With the trigger period
  (0.35 + 0.05 s) this turns the cross at 16 deg / 0.40 s = 40 deg/s.
- `tests/enemies/test_orbiter.gd` with the exact named tests:
  - `test_orbiter_loads_and_builds`
  - `test_orbiter_fires_rotating_cross`
  - `test_orbiter_leaves_after_holding`
- The `.uid` Godot generated for the new test file is included.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_orbiter.gd`
  - 1 script, 3 tests, 3 passing, 57 asserts.
- `timeout 900 tools/run_tests.sh`
  - 119 scripts, 433 tests, 430 passing, 3 pending (pre-existing pending
    tests in `tests/levels/test_mid_boss_stages.gd`,
    `tests/levels/test_stage_1_b18_hookup.gd`,
    `tests/levels/test_stage_2_b18_hookup.gd`, unrelated to this ticket),
    10449 asserts. Whole suite green.

## Sprite key stand-in

The intended key is `enemy_orbiter` (the parallel art bee is drawing it), but
that key is not yet in `docs/ASSET_CONTRACT.md`, so the asset-contract and
level-1 art tests would fail on it. The data currently uses the closest
existing key, `enemy_pulsar` (round parked drone that fires bullet patterns;
its art resolves from `assets/level1/extras/enemy_pulsar.png`). Swap
`sprite_key` to `"enemy_orbiter"` once the art and contract entry land.

## Left / assumptions

- Not wired into any stage, level or wave (per ticket).
- Assumption: "short burst every ~0.35 s" is a two-round burst per stream on a
  0.35 s trigger cadence; the cross rotates 40 deg/s averaged over a trigger
  including the burst gap.
- No shared contracts, assets, data/art, levels or music were touched.
