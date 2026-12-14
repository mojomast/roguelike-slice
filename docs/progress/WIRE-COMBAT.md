# WIRE-COMBAT: parry, bomb, cancel, hold, lock-on, heat

## Done

`CombatKit` (`src/combat/combat_kit.gd`) is the glue. `CombatFeel` owns one
per world and `GameWorld` calls it from the bomb, parry and lethal-hit paths.
The autopilot never presses the new actions, and the primary gun is heat-gated
only after a charge volley or a lock-on release fills the gauge, so a normal
stream still fires on its weapon cooldown.

- **BombRules.** The bomb key still spends an ability charge. `spend_bomb`
  applies the active window, the iframe deadline and the damage figure. A
  second press inside `ACTIVE_S` does not spend another charge. Pickup bombs
  stay instant and do not grant those iframes. Auto-bomb is off until a caller
  turns it on; a lethal hit then spends `AUTO_BOMB_PENALTY` and clears the field
  instead of taking the life.
- **BulletCancelRules.** A bomb snapshots enemy bullets, asks the rules for the
  sampled spawn positions, and plays `bullet_cancel` at each one. The wipe is
  still `cancel_all`, and the points added to `ScoreKeeper` are still the
  existing cancel score, so the pickup-bomb contract is unchanged. A parry
  pays the rules' `parry` value (a reflected laser is exempt from that table,
  so the timing reward pays the same value and still plays a burst).
- **ParryWindow.** Q / right-stick click arms the window. The closest enemy
  bullet inside 48px during that window is removed, scored, and played as a
  cancel burst. Reflectable kinds (`laser`, `energy`, `plasma`) come back as a
  player shot. The field is scanned only while a press is open.
- **HoldAction.** F / left trigger is a charge hold. Completing it fires one
  three-shot volley. Holding through the cooldown does not repeat.
- **LockOnModel.** E / right trigger charges locks on enemies inside a reticle
  ahead of the ship. Release fires one shot per lock at that enemy.
- **HeatGauge.** Each charge bullet and each lock shot calls `try_fire`. The
  shot that fills the gauge still leaves, then the primary gun refuses fire
  until the lockout has elapsed and the gauge has cooled.

## Input

New actions only, added in `InputSetup`. Existing fire, bomb, dash and power
bindings are left as they were.

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| `parry` | Q | right stick click |
| `lock_on` | E | right trigger |
| `charge` | F | left trigger |

## Tests

`tests/integration/test_combat_kit_wire.gd` drives `GameWorld.step`.

Also re-ran `test_player_feel_wire.gd`, `test_bomb_pickup.gd`,
`test_input_setup.gd`, `test_hold_action.gd` and `test_autopilot_v2.gd`
(seeds 0–7 still win, and seed 7 stays deterministic). All passed.
