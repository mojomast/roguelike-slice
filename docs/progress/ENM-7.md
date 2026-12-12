# ENM-7 Progress Note

## What is done
- Added `data/enemies/bomber.tres`: `id = &"bomber"`, medium `hp = 4.0` (4x the dart's
  default 1.0), `hitbox_radius = 16`, `points = 200`, LINEAR move left at 160 px/s
  with no vertical drift, and a single `bomber_drop` pattern on a 1.1 s interval.
- Added `data/patterns/bomber_drop.tres`: one bullet at a fixed 90 degrees (straight
  down), `speed = 45` so it leaves near-still, and an embedded `BulletDef`
  (`id = &"bomber_bomb"`) with `accel = 240`, `radius = 8.0` (larger than the
  normal 4.5 round), `lifetime = 6.0`. The bomb reuses the documented
  `bullet_enemy_big` sprite key.
- Added `tests/enemies/test_bomber.gd` with exactly the three named tests:
  `test_bomber_loads_and_builds`, `test_bomber_drops_bombs_downward`,
  `test_bomber_flies_high`.
- `tests/enemies/test_bomber.gd.uid` is the UID Godot generated for the new test.

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_bomber.gd`: **PASSED**
  (1 script, 3/3 tests, 39 asserts).
- `timeout 900 tools/run_tests.sh`: **PASSED** (96 scripts, 364/364 tests,
  8157 asserts, ~107 s).
- Removed untracked `*.import` files that the headless import pass generated under
  `assets/level1` and `assets/level2`, so only the assigned files remain added.

## What is left
- Nothing for this ticket. The intended art key is `enemy_bomber`; see the
  assumption below.

## Assumptions
- **Sprite key is a placeholder.** The intended key is `enemy_bomber`, drawn by
  the parallel art ticket. `data/enemies/bomber.tres` currently uses the closest
  existing documented key, `enemy_weaver`, for the same reason the sniper uses it.
  Switching to `enemy_bomber` later also needs `docs/ASSET_CONTRACT.md` (outside
  this lease) to document the key, or
  `tests/skins/test_asset_contract.gd::test_contract_lists_every_key_in_use`
  fails.
- The bomber's altitude is a spawn/level concern: the data only fixes a straight
  leftward path with zero vertical velocity. The test spawns it at
  `bounds.size.y * 0.15` and verifies it stays in the top quarter.
- `docs/ASSET_CONTRACT.md` was not edited because it is outside the assigned files.
