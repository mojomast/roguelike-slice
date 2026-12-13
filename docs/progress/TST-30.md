# TST-30 - Enemy data lint (tests only)

## Done

Added `tests/data/test_enemy_data_lint.gd`, a read-only lint over the shipped
enemy data. It touches no production code, data, art or existing tests.

- `test_every_enemy_def_loads_with_sane_stats` walks
  `ResourceDirectory.load_all("res://data/enemies")`, asserts each `.tres`
  loads as an `EnemyDef`, has a non-empty `id` equal to its file basename,
  `hp >= MIN_HP` (1.0), a non-negative move speed and non-negative points.
- `test_every_enemy_sprite_key_resolves` resolves every enemy `sprite_key`
  through the shipped `SkinDef` art sets in `data/art/` (the same
  `SkinDef.lookup` the level 4/5 enemy key tests use).
- `test_every_enemy_in_a_stage_exists` walks `data/stages/*.tres` waves and
  asserts every referenced enemy id is in the enemy catalog and has a
  `data/enemies/<id>.tres` file.

All constants live at the top (`MIN_HP`, `KNOWN_ISSUES`). No time or RNG is
used, so the lint is deterministic and headless-safe.

## Known issues (data not edited)

Five enemies ship `hp < 1.0` and are exempted through `KNOWN_ISSUES` so the
lint stays green without editing data. The owning content ticket should raise
their hp (the test keeps checking their id and sprite key):

| id | hp |
|---|---|
| `dart_swarm` | 0.6 |
| `parasite` | 0.6 |
| `plasma_cell` | 0.5 |
| `rubber_drone_swarm` | 0.8 |
| `swarmling_pack` | 0.5 |

No enemy had an id/basename mismatch, a missing stage reference or an
unresolved sprite key, so `KNOWN_ISSUES` is only needed for the hp floor.

## Test results

- Named run: `timeout 600 tools/run_tests.sh -gselect=test_enemy_data_lint.gd`
  - `res://tests/data/test_enemy_data_lint.gd`: 3/3 passed.
  - (`res://tests/enemies/test_enemy_data_lint.gd` also matches the selector:
    4/4 passed, unchanged.)
- Whole suite: `timeout 900 tools/run_tests.sh`
  - Scripts 388, Tests 1660, Passing 1657, Pending 3 (the expected
    `RenderingDevice` GPU tests), Asserts 87172, 0 failures.
  - Pending/risky tests are only the three Neon Storm GPU tests; nothing in
    this ticket is pending.

## Assumptions

- `EnemyDef` has no literal `speed`/`score` fields, so "speed" is read from
  `move.velocity.length()` (0 when `move` is null) and "score" from `points`.
- Sprite keys are resolved through the union of the shipped `data/art`
  art-set `SkinDef`s; the biomech set's search dirs plus its neon fallback
  cover the older levels.
- The Godot import pass generated many untracked `.import`/`.uid` artifacts in
  the working tree; those were cleaned up so only the assigned files remain.
  `tests/data/test_enemy_data_lint.gd.uid` was kept as required.

## Left

Nothing. A later WIRE ticket owns registering this lint with any external
pipeline; there is no registration or project edit in this ticket.
