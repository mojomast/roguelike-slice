# PWR-2 progress: option formations

## Done
- `OptionTrail` now honours the optional `option_formation` rule (`trail`, `orbit`,
  `fixed`, `spread`). It is read in `update()` directly from `world.rules.values` with an
  empty-string fallback, so existing tests and runs whose RuleSet has no such key still use
  the legacy `mode` set by `PlayerController.apply_rules()`.
- `fixed` alternates options above and below the ship, stacking outward in
  `FIXED_VERTICAL_STEP` tiers.
- `spread` places options on `SPREAD_RADIUS` around the ship's forward arc. The fan step is
  the exported `spread_angle_step`, and `option_angles() -> Array[float]` exposes one
  radians value per option (0 means right; non-spread formations report zero).
- Holding the `power` action for more than 0.5 s cycles trail -> orbit -> fixed -> spread ->
  trail once per hold. `cycle_formation()`, `hold_time`, and the `can_cycle` guard are
  public for tests and the controller integration.
- Formation changes capture the previous per-option positions and linearly blend to the new
  formation over 0.25 s. When no blend is active, `option_position()` uses the unchanged
  trail and orbit calculations.
- Added `tests/player/test_option_formations.gd` with the four contract tests.

## Left
- Godot is unavailable in this sandbox, so the GUT suite could not be executed here. The
  coordinator should run `tools/run_tests.sh` (or at least
  `tools/run_tests.sh -gselect=test_option_formations.gd` plus `test_option_trail.gd`).
- `option_formation` is deliberately not added to `RuleSet.DEFAULTS`: `rule_set.gd` is
  owned by UPG-1, not this ticket. Upgrade content that uses the key needs that follow-up
  default before `RuleSet.apply()` will accept it.
- `can_cycle` is present but `player_controller.gd` could not be edited here. A small
  integration ticket should insert `options.can_cycle = bar.highlighted() == &"" or bar.is_maxed(bar.highlighted())`
  before the `if intent.power:` activation, so the hold gate samples whether a capsule can
  be bought before the buy consumes it.

## Follow-up weapon wiring
`weapon_system.gd` and `player_controller.gd` are outside PWR-2, so spread angles are only
exposed here. The minimal three-line integration for the follow-up ticket is:

1. Add a field to `WeaponSystem`:
   ```gdscript
   var option_fire_angles: Array[float] = []
   ```
2. In `PlayerController.tick()`, after `origins.append_array(options.positions())`, add:
   ```gdscript
   weapons.option_fire_angles = options.option_angles()
   ```
3. In `WeaponSystem._fire()`'s projectile branch, replace the existing `PatternRunner.fire`
   call with this one line (long because the minimal patch avoids restructuring the loop):
   ```gdscript
   PatternRunner.fire(w.pattern, world.bullets, BulletField.Team.PLAYER, o, o + Vector2.from_angle(option_fire_angles[origins.find(o) - 1] if origins.find(o) > 0 and origins.find(o) - 1 < option_fire_angles.size() else 0.0) * 100.0)
   ```

A slightly larger follow-up patch should preferably rewrite that projectile loop with an
index variable rather than using `origins.find(o)`, but the three lines above are the
smallest functional wiring.

## Assumptions
- "rotate" in the ticket title refers to the existing `orbit` formation named in the
  contract and BACKLOG.
- Formation cycling is a player-controlled override of the rule-selected starting
  formation; if the rule or legacy `option_mode` itself changes later, the new base
  formation is applied with the same blend path.
