# WI-CONTINUE-SHAPE — author handoff

Base `80c1562d`; bounded lease in the parent's finish contract. `Hitbox.detach`
now clears the shape RID as well as the area after freeing them. A freed RID
still passes `is_valid()` until cleared. During the detached interval radius
changes now update the component only; attach uses the latest radius.

* `test_hitbox_retirement.gd` checks actual CombatSpace overlap hits before
  detach, disappearance, repeated detach, two offline resizes, distinct fresh
  handles, a newly reachable edge and a final attached shrink.
* `test_identity_continue_shape.gd` drives real main with seed 40, one life,
  no bombs and a lethal player hit. It steps through the game-over delay,
  accepts Continue and verifies radius application before physical respawn,
  followed by a single matching collider. This is a lifecycle reproduction,
  not a campaign run. Before the fix this test failed with the original
  `shape_set_data` null shape backtrace at `Hitbox.set_radius` through
  `RunController._accept_continue` (`/tmp/opencode/wi-continue-red.log`).

Godot 4.8 stable, `XDG_DATA_HOME=/tmp/opencode/wi-continue-user`, final command:

```
tools/run_tests.sh -gdir=res://tests/components,res://tests/core,res://tests/integration -gtest=res://tests/player/test_player.gd,res://tests/player/test_player_pickups_coverage_a.gd,res://tests/player/test_precision_flight.gd,res://tests/run/test_run_arcade_wiring.gd
```

**381/381 passed**, 81 scripts, 7,763 assertions, exit 0. Both named tests ran.
`/tmp/opencode/wi-continue-final.log` has no script, parse, missing-test, skip
or physics errors. Existing unknown-level fixture warning and shutdown
ObjectDB/resource diagnostics remain. An earlier invocation named a nonexistent
`test_player_controller.gd`; corrected to the actual player files above.

The initial broader run including the entire player and run folders timed out
after 360 s during `test_autopilot_v2.gd::test_seeds_zero_to_seven_win`, with
seed 1 reported lost after four sectors (`/tmp/opencode/wi-continue-green.log`).
Parent should compare against its broader campaign regression. No change to
the sim, campaign or existing assertions; no cause assigned to that loss.
Independent review and CI pending.
