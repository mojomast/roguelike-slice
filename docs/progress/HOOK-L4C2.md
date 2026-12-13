# HOOK-L4C2 — Stage 4 opens with toon enemies

## Done

- Replaced the enemy in all 30 stage 4 slots that mirrored stage 2, keeping
  each entry's time, count, formation, path and drop flags. Wave count (54)
  and stage duration (180 s) are unchanged.
- Role/threat mapping for the 30 legacy slots:
  - `dart` -> `sticker_swarm`
  - `weaver` -> `jelly_blob`
  - `walker` -> `eraser_block`
  - `carrier` -> `balloon_bomber`
  - `hatch` -> `paint_can`
  - `spinner` -> `stamp_press`
  - `turret` -> `paint_can`
  - `mine` -> `comic_bubble`
  - `sniper` -> `ink_blot`
  - `bomber` -> `balloon_bomber`
  - `shieldbearer` -> `eraser_block`
  - `splitter` -> `comic_bubble`
  - `lancer` -> `windup_toy`
  - `stalker` -> `pencil_dart`
  - `pulsar` -> `stamp_press`
  - `swarmling` -> `sticker_swarm`
  - `hornet` -> `crayon_sprinter`
  - `orbiter` -> `glue_gunner`
  - `sentinel` -> `eraser_block`
- Updated `tests/levels/test_level_4.gd` only where it pinned stage 4's enemy
  ids to stage 2. The time, count, formation and duration checks stay.
- Added the two contracted tests:
  - `test_stage_4_has_no_stage_2_enemy_at_the_same_time`
  - `test_stage_4_legacy_slots_use_level_4_enemies`
- The art test resolves each enemy's authored level 4 sprite by the level 4
  pipeline's naming convention, `assets/level4/enemy_<id>.png`, because the
  enemy defs still use temporary legacy sprite keys (see ENM-L4A..E).
- Kept all 15 toon enemy ids in stage 4, so
  `test_stage_4_hook.gd::test_stage_4_uses_every_level_4_enemy` and
  `test_stage_4_sets_de.gd` still pass. Density is unchanged (no counts moved).

## Typing roster constraint

`data/typing/segments/l4_time.tres` and `l4_time2.tres` still roster
`dart`, `weaver` and `spinner`, and
`tests/typing/test_typing_level4.gd` pins that each roster enemy appears in
stage 4's waves. Those data and tests are out of this ticket's lease, so the
three ids could not be removed from the stage.

Resolution: all 30 legacy slots are toon enemies, and the three roster ids
remain in three existing later toon waves, replacing duplicate toon waves:

- 98.0 s: `dart` (was `ink_blot`)
- 114.0 s: `weaver` (was `balloon_bomber`)
- 139.0 s: `spinner` (was `paint_can`)

Their original wave times, counts, formations and paths are unchanged, and
none of those times matches a stage 2 wave. So nothing stage 2 spawned at the
same time is reused, and every toon id still appears elsewhere in the stage.
The art test scopes its "every enemy" assertion to the 30 legacy slots and to
every later enemy that is not one of these three intentionally retained typing
roster ids.

## Test results seen

- `tools/run_tests.sh -gselect=test_level_4.gd`: 6/6 passed, 833 asserts.
- `tools/run_tests.sh -gselect=test_typing_level4.gd`: 8/8 passed, 231 asserts.
- `tools/run_tests.sh -gselect=test_stage_4_hook.gd`: 2/2 passed, 136 asserts.
- `tools/run_tests.sh -gselect=test_stage_4_sets_de.gd`: 2/2 passed, 110 asserts.
- `tools/run_tests.sh -gselect=test_level4_autopilot.gd`: 2/2 passed (seeds 0-7
  survived; Windup Giant and Ink Tyrant defeated), 2 asserts, 37.248 s.
- `timeout 900 tools/run_tests.sh` (whole suite): exit 0; 253 scripts, 1051
  tests, 1050 passing, 1 pending (`test_neon_storm.gd::
  test_impulse_semantics_match_cpu` because RenderingDevice is unavailable
  headless), 39,458 asserts, 172.031 s.

## What is left

- Nothing for HOOK-L4C2. The only remaining cleanup is the pre-existing level 4
  enemy defs' temporary sprite keys, which belong to the enemy/art tickets.

## Assumptions

- "Similar role and threat" prioritised low-threat toon analogues so seeds 0-7
  keep surviving; no autopilot or test weakening was needed.
- The level 4 art convention is `assets/level4/enemy_<enemy_id>.png`, matching
  the files the ART-L4 batches shipped.
- Godot's import pass created untracked `.import` and `.uid` files for
  pre-existing files; these were removed after the suite so only the assigned
  files remain changed.
