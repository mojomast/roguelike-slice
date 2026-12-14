# WIRE-STREAK: kill-streak lines in the kill feed

## Done

- `src/ui/kill_feed.gd` now owns one `KillStreakTracker` (`_streak`) and drives
  it from the existing `EventBus.enemy_destroyed` handler with the widget's own
  `_clock`. `_process` calls `_streak.tick(_clock)` after advancing the clock, so
  a streak that simply expires ends without needing another kill.
- Milestones returned by `KillStreakTracker.on_kill` are mapped through
  `MILESTONE_LABELS` (a const dictionary keyed by the tracker's stable ids) and
  pushed as `STREAK x10`, `x25`, `x50`, `x100`. `KillStreakTracker.streak_broken`
  pushes `STREAK ENDED x<length>` via `STREAK_ENDED_FORMAT`.
- Added `static func milestone_text(id: StringName) -> String`, which returns
  `""` for unknown ids.
- Streak/kill pushes share a small `_push_line` helper so they set `_active` and
  queue a redraw the same way kill lines always did.
- Added `tests/ui/test_kill_feed_streak.gd` with exactly the two named tests;
  Godot generated `tests/ui/test_kill_feed_streak.gd.uid` (kept).
- Display only: no gameplay, scoring or RNG change. No wall clock is read; the
  feed's own process delta is the only time source. No new sprite keys, so
  `docs/ASSET_CONTRACT.md` / the level 1 art sets need no change.

## Test results

All run with `timeout 600 tools/run_tests.sh -gselect=<file>.gd` (the full suite
was intentionally not run here; CI is the full-suite gate).

| File | Tests | Passing | Asserts |
|---|---|---|---|
| `test_kill_feed_streak.gd` | 2 | 2 | 14 |
| `test_kill_feed_widget.gd` | 3 | 3 | 14 |
| `test_kill_feed_model.gd` | 4 | 4 | 28 |
| `test_kill_streak_tracker.gd` | 4 | 4 | 38 |
| `test_hud.gd` | 4 | 4 | 7 |
| `test_asset_contract.gd` | 4 | 4 | 456 |
| `test_level_one_art.gd` | 16 | 16 | 530 |

No failures. The new tests pass:
`test_milestone_pushes_a_streak_line` and
`test_broken_streak_pushes_an_ended_line` (`_process` is called directly with a
delta past `KillStreakTracker.GAP_S` to exercise the tick path without waiting).

## Assumptions

- A kill emitted with an empty enemy id is still ignored by the existing handler
  before it reaches `on_kill`, matching the feed's prior display behaviour.
- `clear()` still clears only the visible model; it does not reset the tracker,
  and no caller in `src/` invokes it today.
- Streak lines use the same `KillFeedModel` merge window as kill lines, so two
  identical lines inside one second merge. This is cosmetic only.

## Left

- Nothing in this ticket. CI (ubuntu + windows) remains the full-suite gate.
