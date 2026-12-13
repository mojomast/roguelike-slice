# TST-33: weapon data lint

## What is done

Added a read-only GUT data-lint at `tests/data/test_weapon_data_lint.gd` that
walks every `data/weapons/*.tres` and checks:

- each file loads as `WeaponDef` (the class the weapon tests use);
- `id` is non-empty, equals its file basename, and is unique;
- `damage > 0`;
- a `cooldown` (or a future `fire_rate` field) is `> 0`;
- for weapons with a `PatternDef`, the pattern's `BulletDef` is present, any
  bullet resource under `data/bullets/` exists and loads, and the bullet's
  `sprite_key` is non-empty.

Named tests (exactly as the ticket):

- `test_every_weapon_def_loads_with_sane_fields`
- `test_every_weapon_bullet_and_sprite_key_resolves`
- `test_weapon_ids_match_filenames_and_are_unique`

No data was edited. `KNOWN_ISSUES` is empty: all shipped weapon defs pass.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_weapon_data_lint.gd`
  - Scripts: 1, Tests: 3, Passing: 3, Asserts: 239, All tests passed.
- Whole suite: see "Whole-suite run" below.

## Whole-suite run

- `timeout 1800 tools/run_tests.sh` (the first attempt with the ticket's 900s
  cap hit the wall-clock limit on a shared host at load ~9; the rerun finished
  in 821s)
  - Scripts: 402, Tests: 1707, Passing: 1704, Pending: 3, Asserts: 86940,
    Exit code: 0.
  - The 3 pending are the existing headless GPU tests
    (`RenderingDevice is not available`), unrelated to this ticket. No failures.

## What is left

Nothing in this ticket. Files changed (new only):

- `tests/data/test_weapon_data_lint.gd`
- `tests/data/test_weapon_data_lint.gd.uid`
- `docs/progress/TST-33.md`

## Assumptions

- "Weapon definition class" means `WeaponDef` (`src/weapons/weapon_def.gd`),
  which the existing weapon tests reference.
- `WeaponDef` has no sprite/icon field today; sprite keys come from the
  `BulletDef` a weapon's pattern points at (embedded sub-resources included).
  The lint checks those keys are non-empty as specified, but does not require
  them to be in the asset contract.
- `WeaponDef` has no `fire_rate` field today, so the cadence check passes on the
  `cooldown` default/override. The helper reads a `fire_rate` property if one is
  ever added.
- Per the ticket, weapons with no pattern (beam/rail/chain/missile/ripple) have
  no bullet resource to resolve and are skipped for the bullet/sprite check.
