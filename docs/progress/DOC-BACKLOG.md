# DOC-BACKLOG: sync stale "Remaining" / "Still open" text with the tree

## Done

Read `AGENTS.md`, the whole of `BACKLOG.md`, every level 4/5 stage enemy def, the
two VFX contract tests and the level 4/5 track and `event_map` resources. Only
`BACKLOG.md` and this note changed; no code, data, tests, art or `docs/LEVELS.md`
edits.

## Lines changed and evidence

1. **LVL-4 status paragraph** (BACKLOG.md, "the 15 toon stage enemies ...").
   - Was: `the 15 toon stage enemies with their own enemy_<id> keys`.
   - Now: `each with its own enemy_<id> key ... none still borrows a key, and the
     reused dart, weaver and spinner keep their own earlier keys`.
   - Evidence: `data/stages/stage_4.tres` names 18 enemies. The 15 toon defs
     (`rubber_drone`, `ink_blot`, `windup_toy`, `paint_can`, `comic_bubble`,
     `balloon_bomber`, `jelly_blob`, `crayon_sprinter`, `stamp_press`,
     `pencil_dart`, `sticker_swarm`, `eraser_block`, `glue_gunner`,
     `scribble_wisp`, `origami_crane`) each set `sprite_key = "enemy_<id>"`, and
     `assets/level4/enemy_<id>.png` exists for all 15. The reused `dart` (default
     key `enemy_dart`), `weaver` (`enemy_weaver`) and `spinner` (`enemy_spinner`)
     also keep their own keys. No level 4 stage enemy borrows a key.

2. **LVL-5 status paragraph** (BACKLOG.md, "all 15 biomech stage enemies ...").
   - Was: `all 15 biomech stage enemies with their own enemy_<id> keys`.
   - Now: `each with its own enemy_<id> key ... none still borrows a key, and the
     reused dart and weaver keep their own earlier keys`.
   - Evidence: `data/stages/stage_5.tres` names 17 enemies. The 15 biomech defs
     (`bone_turret`, `cable_snake`, `chrome_wasp`, `coolant_leech`, `forge_drone`,
     `gear_grinder`, `hive_cell`, `marrow_pump`, `nerve_spitter`,
     `piston_crawler`, `rivet_mine`, `sinew_whip`, `slag_spitter`, `steam_vent`,
     `synapse_node`) each set `sprite_key = "enemy_<id>"`, and
     `assets/level5/enemy_<id>.png` exists for all 15. The reused `dart` and
     `weaver` keep their own keys. No level 5 stage enemy borrows a key.

3. **VFX-01 Remaining**.
   - Was: `add test_thousand_plays_allocate_nothing (...)`.
   - Now: `none; test_thousand_plays_allocate_nothing exists in
     tests/vfx/test_vfx_pool_alloc.gd`.
   - Evidence: the test is defined at
     `tests/vfx/test_vfx_pool_alloc.gd:42`.

4. **VFX-14 Remaining**.
   - Was: `add test_gameplay_never_instances_vfx_nodes ...`.
   - Now: `none; test_gameplay_never_instances_vfx_nodes exists in
     tests/vfx/test_vfx_architecture.gd (its scan also skips src/gpu_fx/)`.
   - Evidence: the test is defined at
     `tests/vfx/test_vfx_architecture.gd:52`, and `SKIP_DIRS` includes
     `res://src/vfx` and `res://src/gpu_fx`.

## Other "Remaining" / "Still open" lines checked (left as-is)

- `VFX-11 Remaining`: still open. `data/vfx/event_map.tres` binds 14 signals and
  has no `enemy_destroyed` key, so the dissolve binder is still missing.
- LVL-4 / LVL-5 `Still open: the track carries no set pieces`: still true.
  `data/levels/tracks/level_4_track.tres` and `level_5_track.tres` contain zero
  `set_piece` entries even though `assets/level4/setpieces/` and
  `assets/level5/setpieces/` hold art.
- `VFX-15 Still open`: still open. No `captures/gpu_bench.json` exists and the
  T4 capture/parity items are unchanged.
- `VFX-02` has no `Remaining` line on this base, so there was nothing to clear.

## Test results observed

Both passes were run once with no code changes in the tree:

- `timeout 600 tools/run_tests.sh -gselect=test_asset_contract.gd`
  - 1 script, **4/4 passing**, 456 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_level_one_art.gd`
  - 1 script, **16/16 passing**, 530 asserts, including
    `test_every_contract_key_resolves_from_level1`.

`git clean -fd` removed the `.import` and foreign `.uid` files the first Godot
import pass generated. Final `git status --short`: only `BACKLOG.md` modified and
this note added.

## Assumptions

- "Borrows a key" means a stage enemy's `EnemyDef.sprite_key` points at another
  enemy's key. By that definition no level 4 or level 5 stage enemy borrows one
  now; the reused earlier enemies (`dart`, `weaver`, `spinner`) keep their own
  keys.
- The ticket's read list mentions a `VFX-02 Remaining` line, but no such line
  exists on this base, so none was edited.
- No asset-contract row was added because this ticket adds no sprite key.
