# WIRE-MAGNET: wire MagnetModel into PickupField

## Done

- `src/pickups/pickup_field.gd` now owns one `MagnetModel` in the public
  `magnet` var (so a later pickup/ability can call `start_vacuum`).
- Each `tick(dt, world)` calls `magnet.tick(dt)` once, then per pickup:
  - `reach` is still `capsule_magnet` for capsules and
    `max(capsule_magnet, ORB_MAGNET)` for Essence Orbs;
  - `radius = magnet.effective_radius(reach)`;
  - velocity comes from `magnet.velocity_for(c.position, player_pos, radius,
    drift)` with `drift` being `DRIFT` or `ORB_DRIFT`;
  - the step is `velocity * dt` and is clamped to the distance to the player so
    a pickup can never pass the ship in one tick;
  - outside the radius the model returns `base_drift`, so the capsule path is
    exactly the old drift (bob included) when `capsule_magnet = 0`.
- The old inline `to.normalized() * minf(d, 420.0 * dt)` pull is gone.
- No caller of `start_vacuum` was added.
- Added `tests/integration/test_magnet_wire.gd` with the three named tests.
  Godot generated its `.gd.uid`.
- No data, asset, level, music or art files were touched.

## Test results

### Targeted, passing

`timeout 600 tools/run_tests.sh -gselect=test_magnet_wire.gd`

- Scripts 1, Tests 3, Passing 3, Failing 0, Asserts 8.
- `test_pickups_pull_with_magnet_model_velocity`
- `test_vacuum_pulls_every_pickup_at_max_pull`
- `test_no_magnet_rule_keeps_the_old_drift`

### Existing tests that now fail (read-only, not edited)

`tests/pickups/test_pickup_field.gd::test_tractor_beam_pulls_from_afar`

- `1/2 passed`; line 26: `[0] expected to equal [1]` (`total_collected`).
- Why: that test grants `capsule_magnet = 400.0` and allows 90 ticks (1.5 s)
  for a capsule that starts 424 px from the player. With the old flat pull it
  is collected on tick 79. The model replaces drift and ramps from
  `MIN_PULL = 60` at the rim, so the same capsule needs about 130 ticks
  (2.1-2.4 s) to reach the 26 px collect radius. `docs/progress/WIRE-FEEL.md`
  already predicted this exact conflict and left the model unwired for it.
- I did not edit the test; changing its tick budget or seed is outside this
  ticket's lease and the ticket says to stop and document instead.

`tests/player/test_autopilot_v2.gd::test_seeds_zero_to_seven_win`

- `2/3 passed`; seed 6 fails at line 41:
  `{"seed": 6, "cleared": 3, "outcome": false, "score": 292974, "lives": 0,
  "kills": 325, "deaths": 4, "ticks": 21761,
  "picks": ["scatter_rounds", "fifth_option", "quick_study"]}`
- Why: even with `capsule_magnet = 0`, Essence Orbs use `ORB_MAGNET = 120` and
  therefore now use the model's slower ramped pull instead of the old flat
  420 px/s pull. That moves when orbs are collected on the pinned autopilot
  seed, which shifts power and survivability; `WIRE-FEEL.md` flagged this risk
  too. No magnet upgrade is in seed 6's picks.
- I did not edit the test or re-pin the seed.

### Whole suite

`timeout 900 tools/run_tests.sh` and `timeout 1800 tools/run_tests.sh` both
exceeded their cap in this sandbox; the suite is long (MAGNET-1 recorded 310
scripts / 1270 tests). The longest run completed 224 script blocks:
894 tests recorded, 889 passing, 2 failing (the two above), 3 pending (the
existing `gpu_fx` tests that need a `RenderingDevice`), then timed out inside
`tests/sim/test_modifier_upgrade_smoke.gd` after listing
`test_every_upgrade_can_be_applied_and_a_short_run_completes`. That is a
wall-clock limit, not an assertion failure. All level 1-5 autopilot and
determinism sims that ran before the timeout passed.

So AC-001 (the named test) passes, but AC-002 (whole suite green) cannot be
met without editing the two read-only tests above. The ticket's hard rule wins:
they were left alone.

## Left

- Decide the tractor-beam contract: either retune `MagnetModel.MIN_PULL` /
  ramp so a 400 px reach still closes 424 px in 1.5 s, or amend
  `test_pickup_field.gd` in a ticket that owns it.
- Re-pin or fix autopilot seed 6 in `test_autopilot_v2.gd` under a ticket that
  owns that test, after deciding whether the slower orb pull is wanted.
- Complete a full suite run on a faster machine; the sandbox timed out before
  the sim smoke tests finished.

## Assumptions

- `magnet.tick(dt)` is called unconditionally at the start of `PickupField.tick`
  so a vacuum requested by another system winds down on the fixed clock.
- `velocity_for` receives the pre-move position and the effective radius; the
  returned velocity replaces drift inside the radius and is the drift itself
  outside it.
- The per-tick step is clamped to the player distance before the cosmetic bob
  is added, which keeps the pull from overshooting without changing the old
  drift path.
- `magnet` is public and callers may start a vacuum later; none were added here.
- Vacuum pulls far pickups even when `radius` is 0 because `velocity_for`
  handles vacuum before its radius test.
