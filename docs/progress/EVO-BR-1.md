# EVO-BR-1 — Route branch resources (Program G)

## Done
- Added `RouteOptionDef` (`src/stage/track/route_option_def.gd`): id, label key,
  selection weight, enemy set (embedded `WaveDef` list or `stage_path` to an
  existing `StageDef`), hazard/reward/camera/audio tags, movement/weapon/objective
  tags for the differentiation check, extra `SegmentLayerDef` layers, and an
  optional exit override (`exit_segment`, `ends_route`).
- Added `RouteBranchDef` (`src/stage/track/route_branch_def.gd`): entry segment
  index, segment-local trigger distance, options, rejoin segment, checkpoint id,
  signage lead distance, plus deterministic seeded `pick_option` /
  `pick_option_index` (uses `SeededRng` weights only; no global RNG or clock).
- Added `RouteBranchValidator` (`src/stage/track/route_branch_validator.gd`):
  validates ids, checkpoint, entry/trigger/signage bounds and minimum signage
  lead, option uniqueness and enemy-set references (embedded or stage path),
  reachable forward rejoin or terminal route end on the final segment, safe
  transition spawns around the player entry lane (StageDirector layout
  mirrored), and pairwise option differentiation in at least two of
  composition/movement/hazard/weapon/reward/objective/camera/audio.
- Authored `data/routes/neon_reef_fork_a.tres`: `neon_reef_fork_a`, entering
  segment 2 of the level 1 track at 1024 px with 384 px signage lead, rejoining
  segment 4, checkpoint `neon_reef_fork_a_checkpoint`, three options:
  `upper_atmospheric` (dart/weaver), `maintenance_tunnel` (turret/spinner) and
  `storm_conduit_reflection` (sniper/lancer), each with extra layers and
  distinct tags. All referenced enemies/waves already exist in `data/`.
- Added `tests/stage/test_route_branch.gd` with the three named tests:
  `test_branch_resources_load_and_validate`,
  `test_option_choice_is_deterministic_for_a_seed`,
  `test_validator_rejects_unreachable_exit_and_unsafe_spawn`.

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_route_branch.gd`: 3/3 tests pass,
  131 asserts.
- `timeout 2400 tools/run_tests.sh`: 532 scripts, 2262 tests, 2258 passing,
  4 pre-existing pending/risky (3 RenderingDevice unavailable in gpu_fx tests,
  1 stage_3 chronological hygiene skip), 0 failures.

## Left
- No runtime wiring (by ticket design); a later WIRE ticket owns GameWorld /
  RunController / StageDirector integration and UI signage.

## Assumptions
- `trigger_distance` and `signage_lead_distance` are pixels local to the entry
  segment; `signage_distance() = trigger_distance - signage_lead_distance`.
- `exit_segment == -1` inherits `RouteBranchDef.rejoin_segment`; any other
  negative value is invalid.
- Entry lane is the player position band around `(240, 360)` (half extents
  240x120); the transition safety window is 1.5 s and safe spawn radius 420 px,
  all in validator constants at the top of the file.
- Extra differentiation tags (`movement_tag`, `weapon_tag`, `objective_tag`)
  were added to `RouteOptionDef` beyond the minimum listed fields so the
  validator covers all eight spec dimensions.
