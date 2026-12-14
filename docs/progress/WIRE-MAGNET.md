# WIRE-MAGNET: wire MagnetModel into PickupField (retuned)

## Decision

The first wiring (bee attempt, PR #435) replaced the flat 420 px/s pull with
MagnetModel's ramp (60 px/s at the rim up to 420 px/s on the ship). That broke
two protected tests: `tests/pickups/test_pickup_field.gd::test_tractor_beam_pulls_from_afar`
and `tests/player/test_autopilot_v2.gd::test_seeds_zero_to_seven_win` (seed 6).
Kyle chose to retune instead of touching those tests: the pull speed must
never drop below the old flat 420 px/s.

## Done

- `src/pickups/pickup_field.gd` owns a public `magnet: MagnetModel`
  (`magnet.start_vacuum` / `set_radius_bonus` for later abilities) and ticks it
  once per field tick.
- Movement keeps the original order: drift and bob, orb homing, then the pull
  toward the player, then the collect check on the pre-pull distance.
- The pull applies inside `magnet.effective_radius(reach)` (reach is the
  capsule_magnet rule, or at least ORB_MAGNET for orbs) or anywhere while a
  vacuum burst is active.
- Pull speed is `pull_speed()` = max(PULL_FLOOR = 420, MagnetModel speed).
  MagnetModel.MAX_PULL is also 420, so with no radius bonus and no vacuum the
  motion is identical to the pre-model code; the model only adds reach and the
  vacuum burst.
- `tests/integration/test_magnet_wire.gd` (new, owned by this ticket) was
  rewritten for the retuned contract: floor speed, rim pull, radius bonus,
  vacuum, and unchanged drift.
- No protected test, data, asset or MagnetModel file changed.

## Tests

Run on the box (targeted) and by GitHub CI (whole suite, ubuntu and windows).
