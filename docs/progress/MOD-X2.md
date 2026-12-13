# MOD-X2 progress

## Done

Added six generic, data-only run modifiers under `data/modifiers/`, each a real
trade-off and each using only existing `RuleSet.DEFAULTS` keys:

| File | Effect summary | Score |
|---|---|---|
| `long_haul.tres` | `damage_mult` 0.85 (slower kills) | x1.2 |
| `sprint.tres` | `fire_rate_mult` 1.2 (benefit), `rank_rate` 1.2 (cost) | x1.2 |
| `fragile_fortune.tres` | `shield_hits` -1 (cost), `capsule_drop_bonus` +0.2 | x1.25 |
| `swarm_season.tres` | `rank_rate` 1.15 (more enemies), `damage_mult` 1.15 | x1.25 |
| `shield_tax.tres` | `shield_hits` +1, `score_mult` 0.8 (score pays for it) | x0.8 |
| `grudge_match.tres` | `bullet_speed_mult` 1.25 (cost), `rank_rate` 0.85 (fewer) | x1.2 |

No code, existing modifier, pressure or upgrade data was changed. New test file
`tests/run/test_modifiers_x2.gd` pins the six ids, checks every effect key exists
in `RuleSet.DEFAULTS`, checks each def pairs a benefit with a cost (and only
scores above x1.0 when it carries a cost), and checks the display text/colour
style. `.uid` for the new test was kept.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_modifiers_x2.gd`: **3/3 passed**,
  83 asserts, 0.435 s.
- `timeout 900 tools/run_tests.sh` (whole suite): **274 scripts, 1120 tests,
  1117 passing, 3 pending/risky** (the three `gpu_fx/test_neon_storm.gd` tests
  are pending because RenderingDevice is unavailable headless). 44651 asserts,
  183.568 s. No failures.

## Assumptions

- "Longer stage" and "more/fewer enemies" have no dedicated RuleSet keys, so
  they map to the closest existing keys: lower `damage_mult` drags out kills,
  `rank_rate` stands in for spawn pressure, and `bullet_speed_mult` for bullet
  aggression. No new keys were introduced.
- `shield_tax` is intentionally below x1.0: the extra shield is paid for with
  score, so it is a benefit/cost trade-off without needing a score bonus.
- Existing seeded-pick test (`tests/run/test_sector_modifiers.gd`) still passes;
  no test pins an exact modifier count, so all six were kept.

## Left

Nothing. All named tests and the whole suite pass. Changes left uncommitted.
