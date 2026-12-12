# RUN-9 progress

## What is done

- Added two data-only sector modifiers, using only existing `RuleSet` keys:
  - `data/modifiers/clotting_time.tres`: `bullet_speed_mult 0.85`,
    `fire_rate_mult 0.85`, `score_mult 1.1` (slower enemy bullets and player
    fire, score around x1.1).
  - `data/modifiers/bloodlust.tres`: `rank_rate 1.2`, `hitbox_mult 1.15`,
    `score_mult 1.35` (rank climbs faster, bigger player hitbox as the
    damage-taken penalty, score around x1.35).
- Added `tests/run/test_modifiers_b41.gd` with exactly the contract tests:
  - `test_b41_modifiers_load_and_validate`
  - `test_clotting_time_uses_existing_rule_keys`
  - `test_bloodlust_uses_existing_rule_keys`
- Godot generated `tests/run/test_modifiers_b41.gd.uid` on import; kept it.

## Test results seen

- `tools/run_tests.sh -gselect=test_modifiers_b41.gd`:
  3/3 tests passed, 34 asserts, 0.428s.
- `tests/player/test_autopilot_v2.gd` (seeds 0..7): 3/3 tests passed,
  12 asserts, 41.9s.
- `tests/sim/test_run_sim.gd` (seed-7 weapon draft): 3/3 tests passed,
  7 asserts, 7.9s.
- Full suite (`timeout 900 tools/run_tests.sh`): 167 scripts, 663/663 tests
  passed, 15264 asserts, 59.1s. All green.

## Assumptions / notes

- The ticket allows only existing `RuleSet` keys, so "kills feed rank faster"
  is expressed with `rank_rate` (the only rank key) and the damage-taken
  penalty with `hitbox_mult > 1` (the only key that makes the player easier to
  hit). No new keys and no code.
- Numbers are moderate on purpose. Whole-run sims (`RunSim`) do not apply
  sector modifiers; they still pass unchanged, and the modifiers are also
  deliberately mild enough for real play.
- The import pass created untracked `.import` sidecars under `assets/` and
  `.uid` files under `src/vfx/gore/`. They are Godot import artifacts outside
  this ticket's lease, are untracked (so absent from `git diff HEAD`), and were
  not edited by hand.

## What is left

- Nothing; the named tests, the autopilot/sim runs and the full suite all pass.
