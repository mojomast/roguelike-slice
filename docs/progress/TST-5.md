# TST-5: Level 2-5 combat VFX art coverage guard

## What is done

- Added `tests/skins/test_level_vfx_coverage.gd` with the four named tests:
  - `test_level2_vfx_keys_resolve_in_level_dir`
  - `test_level3_vfx_keys_resolve_in_level_dir`
  - `test_level4_vfx_keys_resolve_in_level_dir`
  - `test_level5_vfx_keys_resolve_in_level_dir`
- Each test loads the level's `LevelDef`, takes `level.art`, clears the skin
  cache, and resolves the six combat VFX keys:
  `explosion_small`, `explosion_large`, `impact_spark`, `smoke_puff`,
  `shockwave_ring`, `muzzle_flash`.
- Every resolved path must start with that level's own art folder prefix:
  level 2 `res://assets/level2/`, level 3 `res://assets/level3/`,
  level 4 `res://assets/level4/`, level 5 `res://assets/level5/`. A path from a
  `search_dirs` entry or the neon fallback fails the test.
- Each resolved entry's `frames` must equal the frame count declared for that key
  in `data/art/level1_keys.tres`, read from the resource at runtime rather than a
  hand-written table. The art table matches the `_strip<N>` suffixes, so the
  animation's frame count is guaranteed to be what the game plays.
- All six keys were present in every level's own folder, so no assertion had to be
  left out. Nothing is listed under "missing keys."
- Test-only change: no production code, data or assets touched.

## Test results seen

- Target: `timeout 600 tools/run_tests.sh -gselect=test_level_vfx_coverage.gd`
  - 1 script, 4 tests, 4 passing, 108 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 258 scripts, 1059 tests, 1058 passing, 1 pending/risky, 39352 asserts.
  - The pending test is the existing GPU-only
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available"), unrelated to this ticket.
  - Exit code 0.

## What is left

- Nothing for this ticket. The guard will fail automatically if a level loses one
  of the six strips, pulls one from a search dir/fallback, or ships a strip whose
  frame count drifts from `data/art/level1_keys.tres`.

## Assumptions

- Level 2's skin (`hardsurface_pixel`) has no `root_dir`; it authors flat in
  `res://assets/level2` as its first `search_dirs` entry. That folder is treated
  as level 2's own root, matching the ticket.
- The expected frame counts live in `data/art/level1_keys.tres`, which is also the
  key map for levels 3-5. Level 2 uses `audition_keys.tres`, but the strip
  `_strip<N>` suffix still supplies the frame count, so the shared table is the
  right source of truth for all four levels.
