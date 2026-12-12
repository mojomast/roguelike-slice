# ENM-L5C progress

## Done

Added three data-only level 5 biomechanical enemies and the two shooter/death
patterns they use. None is wired into a stage, spawned, or referenced by any
level.

| File | What |
|---|---|
| `data/enemies/coolant_leech.tres` | Coolant Leech: SINE slither, 1.8x dart hp, aimed two-bullet pairs every 2.4 s |
| `data/enemies/rivet_mine.tres` | Rivet Mine: slow SINE drift, 1.5x dart hp, eight-bullet death ring |
| `data/enemies/gear_grinder.tres` | Gear Grinder: straight STOP_AND_GO roll that exits faster, no bullets, 3x dart hp |
| `data/patterns/coolant_leech_shot.tres` | Narrow aimed FAN, count 2, speed 250 |
| `data/patterns/rivet_mine_shot.tres` | RING, count 8, speed 110, enemy round |
| `tests/enemies/test_level5_enemies_c.gd` | The three named contract tests |

Machine-readable data choices:

- `coolant_leech`: hp 1.8, points 150, hitbox radius 11, SINE velocity
  `(-210, 0)`, amplitude 28, frequency 2.0, `fire_interval` 2.4, `fire_delay` 0.9.
- `rivet_mine`: hp 1.5, points 110, hitbox radius 14, SINE velocity `(-50, 0)`,
  amplitude 14, frequency 0.5, `death_pattern = rivet_mine_shot`.
- `gear_grinder`: hp 3.0, points 200, hitbox radius 18, STOP_AND_GO
  velocity `(-170, 0)`, `stop_x` 560, `hold_time` 0, exit velocity `(-440, 0)`.
  This uses the existing move kinds; no code change was needed.

## Sprite keys (substitution required)

The spec's intended keys are `enemy_coolant_leech`, `enemy_rivet_mine` and
`enemy_gear_grinder`; the parallel art bee will draw those. Because
`docs/ASSET_CONTRACT.md` is outside this ticket's lease, `tests/skins/
test_asset_contract.gd` would fail if the new keys were used before the contract
is updated. The committed `.tres` files therefore use the closest existing
contract keys:

| Intended key | In use now | Why |
|---|---|---|
| `enemy_coolant_leech` | `enemy_leech` | existing coolant/leech silhouette |
| `enemy_rivet_mine` | `enemy_mine` | existing drifting mine silhouette |
| `enemy_gear_grinder` | `enemy_gunship` | closest existing heavy mechanical hull |

Swap the three `sprite_key` lines to the intended keys once the art lands and
`docs/ASSET_CONTRACT.md` lists them.

## Tests

- Targeted run:
  `timeout 600 tools/run_tests.sh -gselect=test_level5_enemies_c.gd`
  - 3/3 tests passed, 79 asserts.
  - `test_level5_c_enemies_load_and_build`
  - `test_coolant_leech_is_defined`
  - `test_gear_grinder_is_defined`
- Whole suite:
  `timeout 900 tools/run_tests.sh`
  - 195 scripts, 748 tests, 748 passed, 16,917 asserts, about 135 s.
  - No failures. The existing warnings about unknown test-only VFX/sound ids and
    the ObjectDB leak report are pre-existing suite noise, not caused by this
    ticket.

## Left / assumptions

- No wiring into `data/stages` or `data/levels`; the ticket says data only.
- No shared files were edited (`EnemyDef`, `MoveDef`, `PatternDef`,
  `EventBus`, stages, docs contract, assets).
- Progress note is the only doc changed. `.uid` files created by the editor for
  the new test were kept; generated `.import` files under `assets/` were left
  untracked and untouched.
