# HOOK-1 progress: hook batch 1 features into normal play

## Done

- **Pincer telegraph.** `StageDirector.PINCER_TELEGRAPH_VFX` is the single const
  (`&"pincer_telegraph"`) used when a rear-pincer wave warns. Added
  `data/vfx/defs/pincer_telegraph.tres` from the existing `ring` and
  `glow_sprite` blocks, positioned by the director's existing left-edge telegraph
  coordinates. The STG-3 tests still see exactly one `vfx_requested` per pincer
  wave; no test pins the old `&"telegraph"` id.
- **Options.** Added `"option_formation": ""` to `RuleSet.DEFAULTS` so
  `OptionTrail`'s rule is accepted while the legacy `option_mode` default keeps
  every existing run on the trail formation.
  `data/upgrades/spread_formation.tres` sets `option_formation` to `"spread"`
  in the same format as `orbit_formation.tres`.
  `PlayerController` now passes `options.option_angles()` to
  `WeaponSystem.update()`, which gained an optional trailing
  `option_fire_angles: Array[float] = []` parameter (existing callers and tests
  are unchanged). Projectile origins index 0 (the ship) keep heading 0; each
  option origin adds its radians angle to the pattern spin.
- **Ripple.** Added `data/upgrades/ripple_laser.tres` with
  `{"laser_weapon": "ripple"}` and the `weapon` tag, so it rewires the LASER
  slot and counts as a weapon draft.
- **Draft picker.** `RunController` finds `../UI/DraftPicker` with
  `get_node_or_null` (so headless simulations and other scenes without UI keep
  working), connects the picker's local intents, and calls
  `picker.setup(registry, run._draft_rng, run.upgrade_ids)` before emitting
  `upgrades_offered`. Reroll and banish mirror `picker.current_offer()` back into
  `_offer`, so the next `upgrade_chosen` id resolves. Skip converts
  `picker.shards_to_lives()` into extra ships once per three shards, subtracts
  the spent shards, hides the picker, and advances exactly like a pick. The
  autoplay path never calls the picker, so the bot still only picks.
- **Reduced motion.** `CameraRig.add_trauma()` multiplies by
  `Settings.shake_scale()` and becomes a no-op under
  `Settings.reduced_motion()`; `zoom_punch()` is also a no-op under reduced
  motion, and `advance()` applies the same settings. `ZoomPunchBlock`,
  `PostPulseBlock` and `PostStack._on_pulse()` (chroma + flash) short-circuit
  under reduced motion.

## Tests

Named tests, `tools/run_tests.sh -gselect=test_feature_hookup.gd`:

```
6/6 passed.  37 asserts.
test_pincer_telegraph_has_vfx_def
test_spread_formation_upgrade_sets_rule
test_option_angles_reach_weapon_system
test_ripple_upgrade_rewires_laser
test_run_controller_wires_draft_picker
test_reduced_motion_disables_shake_and_punch
```

Whole-run simulation, `tools/run_tests.sh -gselect=test_run_sim.gd`: **3/3
passed**. Seed 7 still wins a full run and still takes `arc_coil` first; seed 5
still clears sector 1.

Full suite, `timeout 900 tools/run_tests.sh`: **220 of 221 tests pass**, 2212 of
2216 asserts. The one failing test is the pre-existing asset contract check
`tests/levels/test_level_one_art.gd::test_every_contract_key_resolves_from_level1`
(4 failed asserts). See the blocker below.

### Seed 0..7 outcomes (full three-sector runs, autopilot + bot draft)

| Seed | Cleared | Outcome | Score | Lives | Kills | Picks |
|---|---|---|---|---|---|---|
| 0 | 3 | won | 160510 | 3 | 195 | arc_coil, bulwark |
| 1 | 3 | won | 149260 | 3 | 197 | ripple_laser, arc_coil |
| 2 | 1 | lost | 59830 | 0 | 105 | arc_coil |
| 3 | 3 | won | 136230 | 2 | 160 | rail_driver, bulwark |
| 4 | 3 | won | 154270 | 2 | 195 | rail_driver, arc_coil |
| 5 | 3 | won | 92990 | 1 | 191 | arc_coil, tractor_beam |
| 6 | 3 | won | 116730 | 1 | 188 | ripple_laser, capsule_rain |
| 7 | 3 | won | 160720 | 3 | 206 | arc_coil, ripple_laser |

## Blocker (existing test, not edited)

The two new upgrade ids add `card_icon_spread_formation` and
`card_icon_ripple_laser` keys. `tests/levels/test_level_one_art.gd` requires
every key named by `data/upgrades/*.tres` to resolve from `assets/level1/`.
Those aliases live in `data/art/level1_keys.tres` (the level-1 art key map),
which is outside this ticket's lease: the hard rules forbid touching
`assets/`, `data/art` and files not in the assigned list. The base suite passes
when the two new cards are removed, which confirms these four asserts (two ids
across the default and level-1 HUD layouts) are the only cause. Per the worker
rules I did not edit the test, skip it, or weaken it, and I did not touch the
art key map. The fix is a one-line alias per new card in
`data/art/level1_keys.tres` (for example reuse existing `mut_*` icons), owned by
the level-art ticket.

## Left

- Wire the two card-icon aliases in `data/art/level1_keys.tres` under a
  level-art ticket; that will make the full suite green without changing this
  code.
- The PWR-2 note about setting `options.can_cycle` before buying a capsule was
  deliberately left out: it is not part of HOOK-1 and `player_controller.gd`
  already forwards the angles this ticket requires.

## Assumptions

- The pincer warning is a left-edge pulse, so the new def reuses the existing
  `ring` + `glow_sprite` blocks at the director's `PINCER_TELEGRAPH_X`; it is not
  a boss-beam telegraph.
- Option angles are applied as pattern spin (degrees) so they work for both
  aimed and fixed player patterns. The ship origin is always index 0 with angle
  0; option 0 is angle index 0.
- `run._draft_rng` is the run's seeded draft stream, so the picker's rerolls
  continue the same deterministic sequence the run uses; sharing that object is
  the minimal way to pass it without changing `RunState` (not in this lease).
- Skip spends shards in whole groups of three and leaves the remainder for the
  next draft.
- Reduced motion fully suppresses shake, zoom punch, chroma and flash. The
  screen-shake slider still scales normal shake.
