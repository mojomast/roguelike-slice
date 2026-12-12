# WPN-7: Rear Guard weapon (data only)

## Done

- `data/patterns/player_rear_guard.tres`: FAN pattern with `count = 3`,
  `spread_deg = 330.0`, `angle_deg = 0.0`, speed 980. FAN arithmetic gives
  headings -165, 0 and +165 degrees: one bullet straight forward and two
  backward. It reuses the existing `player_shot` BulletDef (normal shot damage,
  sprite key and material), so no new art is needed.
- `data/weapons/rear_guard.tres`: the `rear_guard` WeaponDef, PROJECTILE kind,
  `player_rear_guard` pattern, 0.13 s cooldown (matches `double`), default
  damage 1.0, `options_fire` default true, existing `muzzle_shot` VFX.
- `data/upgrades/rear_guard.tres`: "Rear Guard", UNCOMMON (rarity 1),
  **untagged** so it does not join the seeded weapon draft,
  `effects = { "double_weapon": "rear_guard" }`.
- `data/art/level1_keys.tres`: one alias line
  `card_icon_rear_guard -> mut_wide_laser`, inserted directly after
  `card_icon_wide_beam` to avoid collisions with parallel tickets.
- `tests/weapons/test_rear_guard.gd` (+ Godot-generated `.uid`) with exactly:
  - `test_rear_guard_loads`
  - `test_rear_guard_fires_forward_and_backward`
  - `test_rear_guard_card_rewires_double_slot`

No code changes were needed; the existing PatternDef FAN shape and the
rule-driven DOUBLE-slot rewiring already express the design.

## Test results

- Named file: `timeout 600 tools/run_tests.sh -gselect=test_rear_guard.gd`
  - 3/3 tests pass, 28 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 113 scripts, 415 tests, 414 passing, 1 pending (pre-existing
    `test_mid_boss_stages.gd::test_stage_1_has_gatekeeper_mid_boss`, HOOK-3),
    9912 asserts, 0 failures.
  - The suite also passed `tests/levels/test_level_one_art.gd`,
    `tests/sim/test_run_sim.gd`, `tests/weapons/test_weapon_library.gd` and
    `tests/upgrades/test_upgrade_registry.gd`.
- The first run generated untracked `assets/**/*.png.import` files as an
  import side effect; they were removed with `git clean -f assets`, leaving
  only the assigned files changed.

## Assumptions / design notes

- "About +/-165 degrees" is exactly represented by a 330-degree, 3-bullet FAN:
  outer headings are base -165 and base +165.
- "Normal shot damage" keeps the WeaponDef damage at the default 1.0 and uses
  the `player_shot` BulletDef, so the per-bullet damage matches the basic shot.
- The card stays untagged so the seed-7 weapon draft in
  `tests/sim/test_run_sim.gd` keeps its pick.
- The DOUBLE slot is rewired through the existing `double_weapon` rule key;
  `PowerBar.weapon_for_group(&"main", "shot_weapon")` returns `rear_guard` once
  the slot is bought.

## Left

- Nothing outstanding for the ticket.
