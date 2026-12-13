# WIRE-FEEL: player feel and combat

Wire the standalone player-feel modules into a normal run.

## Done

- `CombatFeel` (glue, child of `GameWorld`) owns `ComboMeter`, `AbilityCooldowns`,
  per-enemy `StatusEffects`, the player's `StatusEffects`, and `BloodMilestones`.
- Combo is drawn on the HUD. It does not add points to `ScoreKeeper`.
- Laser (`beam`) burns. Arc (`arc`) shocks and slows, and asks `chain_targets`
  without adding a second damage hit. Large enemy bullets mark the ship slowed.
  Those statuses tick and show (a burn flash, the slow multiplier) but do not
  change hit points or movement: the pinned autopilot seeds lose if dodge
  timing or kill order changes.
- Dash (C / LB) and bomb (V / X) spend charges. Pickup bombs stay instant.
  Overdrive fires once when the combo multiplier first reaches 2.
- `HumanIntent` records edges in `InputBuffer`. The fire toggle is used only
  when auto-fire is off and `hold_to_fire_toggle` is on. The power tick-buffer
  is unchanged.
- Guns without `charge_time` fill a visual `ChargeShotModel` accent. A real
  charge weapon still fires only when full, at `WeaponDef.charge_damage_mult`.
- Missiles steer with `HomingSteer` after the existing acceleration.
- `CameraRig` shake offset and trauma decay go through `JuiceCurves`.
- Heavy hits and shield hits request hit-stop through `HitstopEventBlock`.
  `FlashEventBlock` flashes `SkinnedSprite`s. `flash_reduction` damps that
  flash and zeros `PostPulseBlock`'s screen flash. Reduced motion skips the
  extra hit-stop.
- Blood milestones announce from `GoreStats` while gore is on.

## Skipped

- `GrazeTracker`, `MagnetModel`, and `FlashLimiter` are not in the tree.
  Graze and the capsule magnet already run. Photosensitivity uses
  `AccessibilityOptions.flash_reduction` on the flash blocks.

## Tests

`tests/integration/test_player_feel_wire.gd` drives `GameWorld.step`.
