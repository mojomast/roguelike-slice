# WPN-8: Side Winder (DOUBLE-slot data variant)

## Done

- Added `data/weapons/side_winder.tres`: a PROJECTILE `WeaponDef` with id
  `side_winder`, display name "Side Winder", cooldown 0.13 s, the normal muzzle
  flash, and default (normal shot) damage.
- Added `data/patterns/player_side_winder.tres`: a 3-bullet FAN with
  `spread_deg = 180`, `angle_deg = 0`, which yields headings -90, 0 and +90
  degrees (one bullet straight forward, one straight up, one straight down) at
  the normal player-shot speed. Uses `data/bullets/player_shot.tres`.
- Added `data/upgrades/side_winder.tres`: Uncommon (rarity 1), **untagged** card
  whose `effects` rewires `double_weapon` to `side_winder`. No `weapon` tag, so
  the seeded weapon draft (seed 7) is unchanged.
- Added one alias in `data/art/level1_keys.tres`, directly after
  `card_icon_rear_guard`:
  `card_icon_side_winder -> mut_rear_guard` so the LVL-1 card-icon contract
  resolves.
- Added `tests/weapons/test_side_winder.gd` (named tests below) and the
  Godot-generated `tests/weapons/test_side_winder.gd.uid`.

## Named tests

- `test_side_winder_loads` - AC-001
- `test_side_winder_fires_forward_and_sideways` - AC-002
- `test_side_winder_card_rewires_double_slot` - AC-003

## Test results (commands run)

- `timeout 600 tools/run_tests.sh -gselect=test_side_winder.gd`
  - 3/3 tests passed, 30 asserts.
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd -gexit`
  - 3/3 tests passed (seeds 0..7 win), 12 asserts.
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/sim/test_run_sim.gd -gexit`
  - 3/3 tests passed (including seed-7 weapon draft), 7 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 125 scripts, 451 tests, 450 passing, 1 pre-existing pending
    (`test_stage_1_has_splitter_and_lancer_waves`, HOOK-5A), 10727 asserts.

## Assumptions / notes

- Side Winder uses the stock `player_shot` bullet, so it inherits normal shot
  damage without overriding `damage` on the weapon.
- The card icon reuses the existing `mut_rear_guard` level-1 image; no new art
  was added.
- The project import pass created untracked `*.import` sidecars under
  `assets/level1/` and `assets/level2/`; this ticket did not author or commit
  them.
- No code, sim, autopilot, wave or existing test was changed.
