# WPN-13 — Hemo Lance (data-only LASER-slot beam)

## Done

- Added `data/weapons/hemo_lance.tres`, a BEAM (`kind = 1`) LASER-slot variant
  modelled on `laser.tres`:
  - `width = 9.6` (0.6x the laser's 16.0).
  - `damage = 16.5` per second, a little above the laser's 15.0 so it hits
    harder per tick while keeping damage-per-second about the same.
  - `essence = &"beam"`, reusing `laser_beam` / `beam_impact` VFX.
- Added `data/upgrades/hemo_lance.tres`: Uncommon, untagged, glyph `HL`,
  rewiring `laser_weapon` to `hemo_lance` exactly like `split_beam`.
- Added the card icon alias in `data/art/level1_keys.tres` directly after the
  `card_icon_helix_coil` line:
  `card_icon_hemo_lance -> mut_wide_laser`.
- Added `tests/weapons/test_hemo_lance.gd` with exactly the three named tests.

## Tests run

- `timeout 600 tools/run_tests.sh -gselect=test_hemo_lance.gd`
  - 3/3 tests passed, 26 asserts.
- `timeout 170 tools/run_tests.sh -gselect=test_autopilot_v2.gd`
  - 3/3 tests passed, 12 asserts (seeds 0..7 still win).
- `timeout 170 tools/run_tests.sh -gselect=test_run_sim.gd`
  - 3/3 tests passed, 7 asserts (seed-7 weapon draft unchanged).
- `timeout 900 tools/run_tests.sh` (full suite)
  - 156 scripts, 576/576 tests passed, 13 802 asserts.

## Acceptance criteria

- AC-001 `test_hemo_lance_loads` — passes.
- AC-002 `test_hemo_lance_is_a_narrow_hard_hitting_beam` — passes.
- AC-003 `test_hemo_lance_card_rewires_the_laser_slot` — passes.

## Assumptions / notes

- The beam's colour is not a `WeaponDef` field and the lease excludes new VFX or
  art, so the "crimson" identity lives in the card colour/name; the lance
  reuses the laser's beam renderer and impact sparks.
- The card is untagged on purpose: a `weapon` tag would alter the seeded
  seed-7 weapon draft in `tests/sim/test_run_sim.gd`.
- Godot's import pass generated many untracked `.import` files for pre-existing
  art during the first test run; they were cleaned so only the leased files
  remain changed. Godot recreates them on demand.

## Left

- Nothing; all named tests and the full suite pass.
