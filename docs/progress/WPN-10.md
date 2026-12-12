# WPN-10: Blood Needle

## Status: done

Data-only SHOT-slot weapon variant, modelled on Side Winder.

## What is done

- `data/weapons/blood_needle.tres`: projectile `WeaponDef`, id `blood_needle`,
  cooldown 0.08 s, damage 0.24 per needle, muzzle `muzzle_shot`.
- `data/patterns/player_blood_needle.tres`: FAN of 3 needles, spread 6 deg
  (+/-3 deg), speed 1300 px/s. The pattern embeds its own thin bullet
  (`radius` 3, `visual_size` 24x4, damage 0.24, `bullet_player` art key), so the
  shared `player_shot` bullet and all other patterns are untouched.
- `data/upgrades/blood_needle.tres`: Uncommon, untagged card that sets
  `shot_weapon = "blood_needle"` (same pattern as Side Winder's card, but for
  the main SHOT slot).
- `data/art/level1_keys.tres`: one alias `card_icon_blood_needle` inserted
  directly after `card_icon_side_winder`, reusing `mut_side_winder`.
- `tests/weapons/test_blood_needle.gd` (+ `.uid`) with the three named tests.

Balance: 3 needles x 0.24 every 0.08 s = 9.0 DPS, against `shot.tres` at
1.0 / 0.11 = 9.09 DPS, so DPS stays roughly the same while each needle is
weaker, faster and thinner.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_blood_needle.gd`
  - 1 script, 3 tests, 3 passing, 37 asserts.
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd -gexit`
  - 3 tests, 3 passing, 12 asserts (seeds 0..7 still win).
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/sim/test_run_sim.gd -gexit`
  - 3 tests, 3 passing, 7 asserts (seed-7 weapon draft unchanged).
- `timeout 900 tools/run_tests.sh`
  - 135 scripts, 488 tests, 488 passing, 12096 asserts, all green.

## What is left

Nothing for the ticket. Changes are left uncommitted.

## Assumptions

- An embedded `BulletDef` sub-resource inside `player_blood_needle.tres` is the
  intended way to make each needle weaker/thinner without adding a shared
  `data/bullets/` file that is outside this ticket's lease.
- The card stays untagged so the seed-7 weapon draft is unchanged; it only
  affects the fallback main shot when drafted in a normal run.
- Godot's first import created untracked `*.import` files under `assets/`; they
  are tooling artifacts, not authored changes, and are not part of the ticket.
