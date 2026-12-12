# SCR-1: Wire overflow capsules into the run score

Status: done. `overflow_bank` capsules now visibly raise the run score, the two
named tests exist and pass, and the whole suite is green.

## What changed

- `src/core/event_bus.gd`: new `overflow_scored(points: int, position: Vector2)`
  signal under Scoring. Direction is power/receiver -> core (and any future VFX
  listener); it carries the receiver's world position for presentation hooks.
- `src/components/power_up_receiver.gd`: keeps the existing local
  `overflow_scored(points)` signal (other tests use its one-argument shape) and
  also emits the new EventBus signal with the owning node's world position.
  `owner`/parent are guarded, so a receiver without a `Node2D` parent emits
  `Vector2.ZERO`.
- `src/core/game_world.gd`: when the player is created in `setup_run`, the
  receiver's `overflow_scored` signal is connected (guarded by `is_connected`)
  to `_on_overflow_scored`, which calls `ScoreKeeper.add_overflow` with the
  current `ctx.rules`. No receiver or no rules means no scoring, so headless
  sims without a receiver keep working.
- `src/core/score_keeper.gd`: new `add_overflow(points, rules)` returns the
  awarded points, adds them to `score`, and announces `score_changed` with the
  raw overflow points as `base_points`.

## Score multiplier

Overflow points use `int(points * rules.f("score_mult"))`, matching the other
bonus points (`add_graze` and `add_cancel` both apply `score_mult`). They do
**not** apply the chain multiplier: overflow is not a kill, so it behaves like
a graze (flat bonus x score_mult) rather than like `add_kill`.

## Tests

`tests/core/test_overflow_score.gd`:

- `test_overflow_points_reach_score_keeper` — maxes the bar with
  `capsule_overflow_score = 25` and `score_mult = 2.0`, collects one capsule,
  and asserts the run score rose by exactly 50.
- `test_no_overflow_no_points` — with the card drafted but the bar not maxed and
  the cursor off-bar, one capsule advances the cursor and scores nothing.

Results observed:

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_overflow_score.gd`
  -> 1 script, 2 tests, 2 passing, 3 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 87 scripts, 337 tests, 337 passing, 4164 asserts, 80.297s. This includes
  `tests/sim/test_run_sim.gd`, `tests/player/test_autopilot_v2.gd` (seeds 0..7
  win), `tests/levels/test_level_one_art.gd` and
  `tests/skins/test_asset_contract.gd`.

## Art

No new sprite/art keys were added, so no new image files under `assets/` are
needed. The overflow path can optionally play an existing VFX block later
(`overflow_scored` now carries a position); no new key is proposed by this
ticket.

## Left / follow-ups

- None required for SCR-1. An optional future ticket could listen to
  `EventBus.overflow_scored` for a score popup or capsule VFX; that is
  presentation-only and not needed for the score behaviour.

## Assumptions

- The receiver's local one-argument signal is kept unchanged to avoid breaking
  `tests/upgrades/test_new_rule_keys.gd` (read-only).
- Overflow points are flat (raw rule value x `score_mult`), with no chain
  multiplier, following the graze/cancel bonus style.
- Running the first import regenerated untracked `assets/level1/**/*.import`
  files. They were removed again so only SCR-1's assigned files remain in the
  working tree.
