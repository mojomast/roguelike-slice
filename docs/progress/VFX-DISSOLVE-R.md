# VFX-DISSOLVE-R: round enemy dissolve

## Done
- `assets/vfx/shaders/dissolve.gdshader`: added `uniform float radial` (0..1).
  The final alpha is multiplied by `mix(1.0, 1.0 - smoothstep(0.30, 0.5, d), radial)`
  and the noise threshold is pushed inward from the rim by
  `n -= radial * 0.35 * d`. With `radial = 0` the shader is byte-for-byte the
  same look as before (alpha multiplier is exactly 1, noise offset exactly 0).
- `assets/vfx/materials/dissolve_round.tres`: new ShaderMaterial on the same
  shader with `radial = 1.0` and the old edge/noise settings.
- `data/vfx/defs/enemy_dissolve.tres`: now points at `dissolve_round.tres`;
  color (0.7, 0.85, 1, 1) and duration 0.55 are unchanged, size is 48.
- `data/vfx/event_map.tres`: added `"enemy_destroyed": "enemy_dissolve"`.
  Existing bindings (kill explosion, scoring, loot, gore) are untouched.
- `tests/vfx/test_enemy_dissolve_round.gd` (and its `.uid`): the four named
  tests.
- No new sprite keys were introduced, so `docs/ASSET_CONTRACT.md` and the art
  aliases did not need changes. The two contract tests were still run.

## Tests run (all with `timeout 600 tools/run_tests.sh -gselect=<file>`)
| Test file | Result |
|---|---|
| `test_enemy_dissolve_round.gd` | 4 tests, 4 passing, 38 asserts |
| `test_vfx_defs.gd` | 6 tests, 6 passing |
| `test_flash_event.gd` | 3 tests, 3 passing |
| `test_event_binder.gd` | 2 tests, 2 passing |
| `test_vfx_bus.gd` | 8 tests, 8 passing |
| `test_asset_contract.gd` | 4 tests, 4 passing |
| `test_level_one_art.gd` | 16 tests, 16 passing |

Full GUT suite was deliberately not run in this sandbox (velocity rule); CI is
the full-suite gate.

## Assumptions
- `radial` unset in the shared `dissolve.tres` is treated as 0 (square look).
  The test accepts either unset or explicit 0.
- `enemy_dissolve` keeps `lifetime = 0.8`, `pool_size = 4`, `max_alive = 8`.
- The test binder binds the default map at `_ready`, so no extra wiring is
  needed; `VFX.stats().alive` is the observation point.

## Left
- Nothing in the ticket. Waiting on GitHub CI (ubuntu/windows) for AC-099.
