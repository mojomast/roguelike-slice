# WPN-6: Wave Shot weapon (data only)

## Done

- `data/patterns/player_wave.tres`: single-shot SINGLE pattern (`count = 1`,
  speed 900) with an inline `player_wave_shot` BulletDef. It reuses the existing
  `bullet_player` sprite key and `bullet_tracer` material (no new art key).
  Wave exports: `wave_amplitude = 40.0` px, `wave_frequency = 2.0` Hz, no phase
  step. `pierce = false`, lifetime 2.2 s, damage 1.25, `visual_size` (34, 10)
  for a wider shot than `player_shot`.
- `data/weapons/wave.tres`: `wave` WeaponDef, PROJECTILE, pattern
  `player_wave`, cooldown 0.18 s (slower than `shot` at 0.11 s), damage 1.25,
  `options_fire`, existing `muzzle_shot` VFX.
- `data/upgrades/wave_shot.tres`: "Wave Shot", UNCOMMON (1), **untagged** so it
  does not join the seeded weapon draft, `effects = { "shot_weapon": "wave" }`.
- `data/art/level1_keys.tres`: one alias line
  `card_icon_wave_shot -> mut_wide_laser`, inserted directly after
  `card_icon_tractor_beam`.
- `tests/weapons/test_wave_shot.gd` (+ Godot-generated `.uid`) with exactly:
  - `test_wave_shot_loads`
  - `test_wave_shot_bullets_weave`
  - `test_wave_shot_card_rewires_shot_slot`

No code changes were needed: the WPN-4 `BulletDef` wave exports already drive
the weave in `BulletField.step`.

## Test results

- Named file: `timeout 600 tools/run_tests.sh -gselect=test_wave_shot.gd`
  - 3/3 tests pass, 30 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 107 scripts, 397 tests, 396 passing, 1 pending (pre-existing
    `test_mid_boss_stages.gd::test_stage_1_has_gatekeeper_mid_boss`, HOOK-3),
    9206 asserts, 0 failures.
- The first suite run generated untracked `assets/**/*.png.import` files as an
  import side effect; they were removed with `git clean -fd assets`, leaving
  only the assigned files changed.

## Assumptions / design notes

- "Wide" is expressed through the bullet's `visual_size` (34 x 10 vs the basic
  shot's 30 x 9) and the 40 px weave amplitude; collision radius is 7.
- The SHOT slot is the base fallback (`shot_weapon`) rather than a leveled
  power-bar slot, so `PowerBar.weapon_for_group(&"main", "shot_weapon")`
  returns `wave` as soon as the card is drafted.
- Damage lives on the inline BulletDef (as in `player_helix`) and is mirrored on
  the WeaponDef for consistency, both 1.25 (> the 1.0 basic shot).
- The card deliberately stays untagged to keep the seed-7 weapon draft in
  `tests/sim/test_run_sim.gd` unchanged.

## Left

- Nothing outstanding for the ticket.
