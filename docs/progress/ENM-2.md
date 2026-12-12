# ENM-2: Ground hatch and walker enemies (bespoke scenes)

## Done

- Added `src/components/ground_walker.gd` (`GroundWalker`). It extends `Mover`
  so a bespoke scene still fills the shared Mover slot the existing enemy
  factory contract tests look for, but overrides the movement:
  - snaps to the floor on the first tick and then hugs it;
  - uses `WorldContext.terrain_height_at` behind `has_method` when the terrain
    track (STG-2) lands, otherwise the exported `floor_y` (default 640);
  - walks toward the player's x and mirrors its `SkinnedSprite` (`flip_h`)
    when the player is to its left;
  - hops gaps: with terrain available it samples `gap_lookahead` ahead and
    calls `hop()` when the surface drops by more than `gap_drop`. All motion
    is deterministic (no RNG).
- Added `src/components/hatch_gate.gd` (`HatchGate`). It cycles
  closed -> open -> closed on exported `closed_time` / `open_time`, toggles
  the sibling `Emitter.enabled` only while open, and emits `opened` /
  `closed`.
- Added bespoke scenes `src/enemies/scenes/walker.tscn` and
  `src/enemies/scenes/hatch.tscn`, built from `Entity`, `SkinnedSprite`,
  `Health`, `Hitbox`, plus `GroundWalker` (walker) and `Mover`, `Emitter`,
  `HatchGate` (hatch).
- Added `data/enemies/walker.tres` and `data/enemies/hatch.tres` with
  `scene` pointing at those scenes (so `EnemyFactory` line 10 instantiates
  them untouched).
- Added `data/patterns/hatch_fan.tres`: aimed 3-bullet fan, 28 degree spread,
  170 px/s, `enemy_round` bullets. The hatch scene's Emitter holds it with a
  1.0 s interval and 0.4 s initial delay.
- Added `tests/components/test_ground_walker.gd` with exactly the four named
  tests.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_ground_walker.gd`
  - 1 script, 4 tests, 4 passing, 103 asserts.
- `timeout 900 tools/run_tests.sh`
  - 64 scripts, 250 tests, 250 passing, 2590 asserts.
- The import pass created untracked `assets/level1/**/*.import` files as a
  side effect; those were deleted again so the working tree only contains the
  ENM-2 files. `.uid` files Godot generated for the new `.gd` files are kept.

## Assumptions / notes

- **Art keys are reused, not invented.** Both defs set
  `sprite_key = "enemy_turret"` (the existing floor-dweller key) so
  `tests/skins/test_asset_contract.gd` and
  `tests/levels/test_level_one_art.gd` stay green without touching
  `docs/ASSET_CONTRACT.md`. Proposal for the art ticket:
  - `enemy_walker` (logical 44x40, 1 frame or 2-frame walk strip; legs at the
    bottom edge, art faces right).
  - `enemy_hatch` (logical 44x40, strip 2: closed/open, or 1 frame with the
    barrel hidden).
  Once documented, switch the two `sprite_key` fields and the scenes'
  `SkinnedSprite.asset_key`.
- **Scene is authoritative for component values.** `EnemyFactory` only
  instantiates `def.scene`; it does not copy `hp`, `hitbox_radius` etc. into
  the scene. To keep `tests/enemies/test_enemy_factory.gd` green (it asserts
  the built entity's `Health.max_hp` equals `def.hp`) the walker scene Health
  is 8.0 / def hp 8.0 and hatch scene Health is 12.0 / def hp 12.0. Change
  both together if the numbers move.
- **Hatch movement.** The hatch rides the stage scroll through a `Mover`
  (`SCROLL` kind, zero extra velocity) because the existing factory contract
  test requires a Mover on every enemy entity. The walker's `GroundWalker`
  *is* its Mover; its own def `move` is a zero-velocity placeholder.
- **Gap hopping is dormant until STG-2.** With no `terrain_height_at` in
  `WorldContext` yet, the walker simply hugs `floor_y`; the hop path is
  exercised directly through `GroundWalker.hop()` in
  `test_walker_stays_on_floor`. When STG-2 adds the terrain track, only
  `terrain_height_at` needs to be wired up.
- **No wave uses walker/hatch yet**, as specified; stage data is a follow-up.
- Files left uncommitted; only the ENM-2 assigned paths changed.
