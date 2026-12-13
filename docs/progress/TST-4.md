# TST-4: Level 4/5 enemy and boss art coverage guard

## What is done

- Added `tests/skins/test_level45_art_coverage.gd` with the two named tests:
  - `test_level4_enemy_and_boss_keys_resolve_in_level_dir`
  - `test_level5_enemy_and_boss_keys_resolve_in_level_dir`
- The key set is walked from the shipped data, not listed by hand:
  - `level.stage` (composed through `level.track.compose_stage` when a track exists),
  - every wave's `EnemyDef.sprite_key`,
  - recursive `death_spawn` children and `spawn_id` children resolved through
    `data/enemies/`,
  - `mid_boss`, every `extra_mid_bosses` entry and the end `boss`,
  - each boss's `sprite_key`, `core_sprite_key` and every `BossPartDef.art_key`.
- Each collected key is resolved through the level's `SkinDef.lookup` and must land
  on a path under that skin's own `root_dir` (`res://assets/level4` /
  `res://assets/level5`). A path from `search_dirs` or the neon fallback does not
  count.
- Only boss core keys are allow-listed in `BOSS_CORE_KEYS`, because their bespoke
  art is still in flight and the shared `*_core` stand-in is expected.
- Test-only change: no production code, data or assets touched.

## Test results seen

- Target:
  `timeout 600 tools/run_tests.sh -gselect=test_level45_art_coverage.gd`
  - 1 script, 2 tests, 2 passing, 14 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 234 scripts, 906 tests, 905 passing, 1 pending/risky.
  - The pending test is the existing GPU-only
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available"), unrelated to this ticket.
  - Exit code 0.

## Keys still missing from the level's own root

These are currently not asserted, per the ticket ("keep that assertion out of the
diff"). They resolved through a search dir or the neon fallback instead of the
level's own folder, so the art for them still has to land (or the art set needs
`data/art/*_keys.tres` aliases mapping the game keys to the level-specific file
names). Boss core keys are the only allow-listed exception and are omitted below.

### level_4 (`res://assets/level4`)

Resolved in the level folder already: `boss_ink_tyrant`, `boss_windup_giant`.

Missing:
`enemy_bomber`, `enemy_carrier`, `enemy_clotter`, `enemy_dart`, `enemy_hornet`,
`enemy_lancer`, `enemy_mine`, `enemy_orbiter`, `enemy_pulsar`, `enemy_sentinel`,
`enemy_shieldbearer`, `enemy_sniper`, `enemy_spinner`, `enemy_splitter`,
`enemy_stalker`, `enemy_swarmling`, `enemy_turret`, `enemy_weaver`.

(`boss_core_warden_core` is allow-listed.)

### level_5 (`res://assets/level5`)

Resolved in the level folder already: `boss_forge_core`, `boss_hive_guardian`.

Missing:
`enemy_bomber`, `enemy_brood_pod`, `enemy_carrier`, `enemy_dart`, `enemy_gunship`,
`enemy_hornet`, `enemy_lancer`, `enemy_leech`, `enemy_marrow_turret`, `enemy_mine`,
`enemy_orbiter`, `enemy_pulsar`, `enemy_sentinel`, `enemy_shieldbearer`,
`enemy_sniper`, `enemy_spinner`, `enemy_splitter`, `enemy_stalker`,
`enemy_swarmling`, `enemy_turret`, `enemy_vein_crawler`, `enemy_weaver`.

(`boss_core_warden_core` is allow-listed.)

## Assumptions

- "Every enemy and boss sprite key the level can spawn" includes recursive
  death-spawn/spawner children and boss part art, since those are sprites spawned
  during the level.
- `level.track.compose_stage` is used when a track exists, because that is the
  stage the director actually plays. The level 4/5 tracks add no waves today, so
  the key set matches the raw stage.
- Missing keys are left unasserted until the art or art-set aliases land; once
  they do, the same dynamic walk starts asserting them automatically.
