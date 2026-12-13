# TST-10: Level bullet art coverage guard

## What is done

- Added `tests/skins/test_level_bullet_coverage.gd` with the four named tests:
  - `test_level2_bullet_keys_resolve_in_level_dir`
  - `test_level3_bullet_keys_resolve_in_level_dir`
  - `test_level4_bullet_keys_resolve_in_level_dir`
  - `test_level5_bullet_keys_resolve_in_level_dir`
- The bullet key set is walked from the shipped data, not listed by hand:
  - `level.stage` (composed through `level.track.compose_stage` when a track exists),
  - every wave's `EnemyDef.patterns` and `death_pattern` bullets,
  - recursive `death_spawn` children and `spawn_id` children resolved through
    `data/enemies/`,
  - `mid_boss`, every `extra_mid_bosses` entry and the end `boss`,
  - every `BossPhaseDef.patterns` and `BossPartDef.patterns` bullet.
- Each collected `BulletDef.sprite_key` is resolved through the level's `SkinDef`
  and must land on a path under that skin's own art folder:
  - level 2: `res://assets/level2` (flat folder; the skin has no `root_dir`, so
    its first entry in `search_dirs` is the level folder),
  - level 3: `res://assets/level3`,
  - level 4: `res://assets/level4`,
  - level 5: `res://assets/level5`.
- A path from `search_dirs` or the neon fallback does not count.
- Test-only change: no production code, data or assets touched.

## Test results seen

- Target: `timeout 600 tools/run_tests.sh -gselect=test_level_bullet_coverage.gd`
  - 1 script, 4 tests, 4 passing, 47 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 262 scripts, 1067 tests, 1066 passing, 1 pending/risky, 39759 asserts.
  - Exit code 0.
  - The pending test is the existing GPU-only
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available"), unrelated to this ticket.

## Keys not asserted against the level's own folder

### level_2 (`res://assets/level2`)

`assets/level2` currently ships enemy, boss, pickup and VFX art but no
`bullet_*.png` at all. The four bullet keys level 2's stage can fire are listed
in `LEVEL_2_BULLET_KEYS_OUTSIDE_LEVEL_DIR` with the reason above, so they are
allow-listed rather than asserted:

- `bullet_enemy_big` - resolves through `assets/auditions/hardsurface_pixel`
  (`bullet_enemy.png` via the hard-surface key map).
- `bullet_enemy_needle` - no file anywhere; `SkinDef.lookup` returns `{}` and the
  bullet draws with its procedural material.
- `bullet_enemy_round` - same audition fallback as `bullet_enemy_big`.
- `bullet_enemy_violet` - same audition fallback as `bullet_enemy_big`.

Once level 2's bespoke bullet PNGs land in `assets/level2`, remove the matching
entry from the allow-list and the same dynamic walk starts asserting it.

### level_3 / level_4 / level_5

Every collected key resolves inside the level's own folder today; nothing is
allow-listed:

- level 3: `bullet_enemy_big`, `bullet_enemy_curve`, `bullet_enemy_needle`,
  `bullet_enemy_round`, `bullet_enemy_violet`.
- level 4: `bullet_enemy_big`, `bullet_enemy_needle`, `bullet_enemy_round`,
  `bullet_enemy_violet` (its stage does not fire the curve bullet).
- level 5: `bullet_enemy_big`, `bullet_enemy_curve`, `bullet_enemy_needle`,
  `bullet_enemy_round`, `bullet_enemy_violet`.

## Assumptions

- "Bullet defs used by its stage's enemies and bosses" means bullets reachable
  from stage waves, recursive enemy death/spawner children, mid-bosses, extra
  mid-bosses, the end boss and boss phase/part patterns. Typing-mode rosters are
  not walked, matching the existing enemy-art coverage guard; typing mode does
  not fire the rosters' enemy patterns.
- `level.track.compose_stage` is used when a track exists, because that is the
  stage the director plays and it can add waves.
- Level 2's own folder is the flat `assets/level2` (first `search_dirs` entry),
  per the ticket; its later `search_dirs` and fallback are deliberately not
  accepted as level-local.
