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
- `HumanIntent` records dash and bomb edges in `InputBuffer`. Fire uses the
  pause-menu path from #410: `follow_settings`, `Settings.auto_fire`, and
  `AccessibilityOptions.fire_is_toggle()` into `_fire_latched`. The power
  tick-buffer is unchanged.
- Guns without `charge_time` fill a visual `ChargeShotModel` accent. A real
  charge weapon still fires only when full, at `WeaponDef.charge_damage_mult`.
- Missiles steer with `HomingSteer` after the existing acceleration.
- `CameraRig` shake offset and trauma decay go through `JuiceCurves`.
- Heavy hits and shield hits request hit-stop through `HitstopEventBlock`.
  `FlashEventBlock` flashes `SkinnedSprite`s. `flash_reduction` damps that
  flash and zeros `PostPulseBlock`'s screen flash. Reduced motion skips the
  extra hit-stop.
- Blood milestones announce from `GoreStats` while gore is on.
- `GrazeTracker` fills from enemy bullets in the near-miss band
  (`hitbox radius` to `radius + GRAZE_MARGIN`). The HUD draws the reserve
  and banners `GRAZE` when it fills, then the meter spends. Score graze
  points stay on `BulletField.graze` / `ScoreKeeper`.

## Skipped

- `FlashLimiter` is not in the tree. Photosensitivity uses
  `AccessibilityOptions.flash_reduction` on the flash blocks.
- `MagnetModel` stays unwired. `PickupField` already pulls capsules inside
  `capsule_magnet` at a flat 420 px/s on top of drift. The model's ramp
  (60 px/s at the rim, and it replaces drift) cannot collect the capsule in
  `tests/pickups/test_pickup_field.gd` `test_tractor_beam_pulls_from_afar`
  (400 px reach, 1.5 s). That test is not this ticket's to edit, and a
  slower pull would also move when magnet upgrades and essence orbs are
  collected on the pinned autopilot seeds.

## Tests

`tests/integration/test_player_feel_wire.gd` drives `GameWorld.step`.
