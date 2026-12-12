# ENM-L5D: Level 5 enemies D

## Done

Added three data-only level 5 enemies, none wired into a stage:

- **Steam Vent** (`data/enemies/steam_vent.tres`): `SCROLL` mover so it rides
  the floor at stage scroll speed, hp 2.0 (2x a dart), fires a short vertical
  three-bullet puff every 2.5 s.
- **Cable Snake** (`data/enemies/cable_snake.tres`): wide `SINE` mover
  (amplitude 100, frequency 0.8), hp 2.0, fires one fast (520 px/s) aimed shot
  every 2.0 s.
- **Hive Cell** (`data/enemies/hive_cell.tres`): slow linear drift, hp 1.8,
  no live volley; `death_pattern` is the existing 8-bullet `scatterling_ring`,
  which `DeathBurst` fires on death.

Patterns:

- `data/patterns/steam_vent_shot.tres`: `steam_vent_shot`, FAN of 3,
  spread 18 deg, speed 150, heading -90 (straight up), not aimed.
- `data/patterns/cable_snake_shot.tres`: `cable_snake_shot`, SINGLE aimed
  needle at 520 px/s.

Tests: `tests/enemies/test_level5_enemies_d.gd` with exactly the three named
functions (plus `.uid`).

## Sprite key note

Intended keys `enemy_steam_vent`, `enemy_cable_snake`, `enemy_hive_cell` are
not yet in `docs/ASSET_CONTRACT.md` (that file is outside this ticket's lease),
so `tests/skins/test_asset_contract.gd` would fail on an undocumented key. Per
the ticket, the defs fall back to the closest documented existing keys:

| Enemy | Intended key | Shipped fallback |
|---|---|---|
| Steam Vent | `enemy_steam_vent` | `enemy_turret` (floor base) |
| Cable Snake | `enemy_cable_snake` | `enemy_weaver` (sine flyer) |
| Hive Cell | `enemy_hive_cell` | `enemy_brood_pod` (pod/hive) |

Once the parallel art lands and the contract is updated, swap only the
`sprite_key` fields.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_level5_enemies_d.gd`
  -> 1 script, 3 tests, 3 passing, 103 asserts.
- Full suite: `timeout 900 tools/run_tests.sh`
  -> 201 scripts, 770 tests, 770 passing, 17,531 asserts (113.6 s).

Godot exits with the usual leak warnings at shutdown; GUT reports all tests
passing.

## Assumptions / left

- No stage references the new ids yet (by design).
- Hive Cell reuses `scatterling_ring` rather than adding a third pattern file,
  which the ticket allows.
- Steam Vent uses `MoveDef.Kind.SCROLL`; with no terrain it simply drifts with
  `WorldContext.scroll_speed`.
- No files outside the assigned list were edited. Running the import pass
  produced untracked `.import`/`.uid` sidecars for pre-existing project files;
  they are not part of this change.
