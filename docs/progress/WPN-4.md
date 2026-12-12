# WPN-4: Helix weapon (wave motion)

## Done

- `src/bullets/bullet_def.gd`: optional `wave_amplitude` (px, 0 = off),
  `wave_frequency` (Hz), `wave_phase` (radians) and `wave_phase_step` (radians added
  per shot). Defaults leave every existing bullet unaffected.
- `src/bullets/bullet_pool.gd`: per-bullet `phase` packed array, set on `add()` and
  carried through the swap-remove.
- `src/bullets/bullet_field.gd`: spawn advances a per-BulletDef shot counter to give
  each shot its phase. `step()` offsets motion perpendicular to the current velocity
  by `amplitude * sin(2*pi*f*t + phase)` using the offset delta, so the bullet weaves
  around its travel line instead of drifting.
- `data/patterns/player_helix.tres`: two-shot FAN (0 spread) with an inline
  `player_helix_shot` BulletDef: amplitude 26 px, frequency 3 Hz, phase step pi,
  damage 1.6, lifetime 2.2 s, speed 760. Reuses the existing `bullet_player` sprite
  key and `bullet_tracer` material, so no new art key.
- `data/weapons/helix.tres`: PROJECTILE weapon, cooldown 0.30 s, `options_fire`,
  existing `muzzle_shot` VFX.
- `data/upgrades/helix_coil.tres`: RARE (2), rewires `laser_weapon` to `helix`.
  Deliberately **not** tagged `weapon` so the fixed-seed weapon draft in
  `tests/sim/test_run_sim.gd` (seed 7) is unchanged.
- `data/art/level1_keys.tres`: one alias `card_icon_helix_coil -> mut_wide_laser`,
  inserted directly after `card_icon_hair_trigger`.
- `tests/weapons/test_helix.gd` (+ Godot-generated `.uid`) with exactly:
  - `test_wave_motion_default_off`
  - `test_helix_bullets_weave_in_opposite_phase`
  - `test_helix_coil_rewires_laser_slot`

## Assumptions / design notes

- `PatternDef` is outside this lease, so per-shot phases come from a BulletDef
  `wave_phase_step` advanced per spawn instead of new pattern fields. Helix's inline
  bullet sets it to pi, giving the two paired shots opposite phase. Consecutive
  pairs also alternate, so every pair stays mirrored.
- `wave_amplitude == 0` short-circuits all wave work: existing bullets keep the
  exact straight-line motion (verified by the default-off test).
- The wave offset is applied in `BulletField.step`, the single stepping point for
  both pools; collision shapes and rendering read the same `pos`, so hits match
  the visible weave.

## Test results

- Named file: `timeout 600 tools/run_tests.sh -gselect=test_helix.gd`
  - 3/3 tests pass, 32 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 96 scripts, 364 tests, 364 passing, 8147 asserts.
- The first suite run generated untracked `assets/**/*.png.import` files as an
  import side effect; they were removed with `git clean`, leaving only the assigned
  files changed.

## Left

- Nothing outstanding for the ticket. Wave motion is available to any future bullet
  def by setting the new exports.
